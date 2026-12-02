import Foundation
import Observation

enum SearchKind: Int, CaseIterable, Identifiable, Hashable {
    case songs = 1
    case albums = 10
    case artists = 100
    case playlists = 1_000
    case podcasts = 1_009

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .songs: L10n.string("ui.search.kind.songs")
        case .albums: L10n.string("ui.search.kind.albums")
        case .artists: L10n.string("ui.search.kind.artists")
        case .playlists: L10n.string("ui.search.kind.playlists")
        case .podcasts: L10n.string("ui.search.kind.podcasts")
        }
    }
}

enum APIError: LocalizedError {
    case requestEncoding
    case invalidResponse
    case emptyResponse(statusCode: Int)
    case server(statusCode: Int, message: String)
    case noPlayableSource
    case notLoggedIn

    var errorDescription: String? {
        switch self {
        case .requestEncoding:
            L10n.string("ui.error.api.request_encoding")
        case .invalidResponse:
            L10n.string("ui.error.api.invalid_response")
        case .emptyResponse(let statusCode):
            L10n.format("ui.error.api.empty_response", statusCode)
        case .server(let statusCode, _):
            L10n.format("ui.error.api.server_code", statusCode)
        case .noPlayableSource:
            L10n.string("ui.error.api.no_playable_source")
        case .notLoggedIn:
            L10n.string("ui.error.api.login_required")
        }
    }
}

@MainActor
@Observable
final class NeteaseAPI {
    @ObservationIgnored
    private let settings: AppSettings

    @ObservationIgnored
    let client: NeteaseDirectClient

    init(settings: AppSettings, session: URLSession = .shared) {
        self.settings = settings
        client = NeteaseDirectClient(settings: settings, session: session)
    }

    func recommendedPlaylists(limit: Int = 10) async throws -> [Playlist] {
        // QQ 移植：musicu.fcg 每日推荐歌单（playlist.fusion 接口）。
        try await QQMusicService.shared.discoveryPlaylists(limit: limit)
            .map(QQMusicAdapter.playlist)
    }

    func newAlbums(limit: Int = 10, area: String? = nil) async throws -> [Album] {
        // QQ 移植：newalbum.NewAlbumServer；area 字符串转 QQ 数字分区码。
        try await QQMusicService.shared.newAlbums(
            area: Self.qqAlbumAreaCode(area ?? settings.musicArea),
            limit: limit,
            offset: 0
        )
        .map(QQMusicAdapter.album)
    }

    /// MeloX 地区串（ALL/ZH/EA/KR/JP…）→ QQ 新碟 area 码
    /// （0 全部 / 1 内地 / 2 港台 / 3 欧美 / 4 日韩）。
    nonisolated private static func qqAlbumAreaCode(_ area: String) -> Int {
        switch area.trimmingCharacters(in: .whitespacesAndNewlines).uppercased() {
        case "ZH", "CN": return 1
        case "HK", "TW": return 2
        case "EA": return 3
        case "KR", "JP": return 4
        default: return 0
        }
    }

    func toplists() async throws -> [Playlist] {
        // QQ 移植：峰尖榜总览；toplistType 置为 "QQ" 使 isOfficialToplist 成立。
        try await QQMusicService.shared.topLists().map { top in
            Playlist(
                id: top.id,
                name: top.name,
                coverURLString: top.coverURL?.absoluteString,
                playlistDescription: top.topSongNames.joined(separator: "、"),
                trackCount: 0,
                updateFrequency: top.subTitle,
                toplistType: "QQ"
            )
        }
    }

    func topArtists() async throws -> [Artist] {
        // QQ 移植：musicu 热门歌手榜。
        try await QQMusicService.shared.singers(limit: 30).map(QQMusicAdapter.artist)
    }

    func playlists(category: String, offset: Int = 0, limit: Int = 50) async throws -> [Playlist] {
        switch category {
        case "推荐歌单":
            return try await recommendedPlaylists(limit: limit)
        case "排行榜":
            return try await toplists()
        case "精品歌单":
            let response: TopPlaylistsResponse = try await client.eapi(
                "/api/playlist/highquality/list",
                data: ["cat": "全部", "limit": limit, "lasttime": 0, "total": true]
            )
            return response.playlists
        default:
            let response: TopPlaylistsResponse = try await client.eapi(
                "/api/playlist/list",
                data: ["cat": category, "order": "hot", "offset": offset, "limit": limit, "total": true]
            )
            return response.playlists
        }
    }

    func playlist(
        id: Int,
        trackLimit: Int? = 100
    ) async throws -> Playlist {
        // QQ 移植：cdinfo 一次取元数据与曲目（峰尖榜 / 公开歌单 / 我喜欢）。
        let (qqPlaylist, qqSongs) = try await QQMusicService.shared.playlistDetail(
            listID: id
        )
        var playlist = QQMusicAdapter.playlist(qqPlaylist)
        let mapped = qqSongs.map(QQMusicAdapter.song)
        if let trackLimit {
            playlist.tracks = Array(mapped.prefix(max(trackLimit, 0)))
        } else {
            playlist.tracks = mapped
        }
        playlist.trackIDs = playlist.tracks.map { TrackReference(id: $0.id) }
        if playlist.trackCount == 0 {
            playlist.trackCount = mapped.count
        }
        return playlist
    }

    func album(id: Int) async throws -> (Album, [Song]) {
        let response: AlbumDetailResponse = try await client.eapi("/api/v1/album/\(id)")
        return (response.album, response.songs)
    }

    func albumSubscriptionStatus(id: Int) async throws -> Bool {
        let response: AlbumDynamicResponse = try await client.weapi(
            "/api/album/detail/dynamic",
            data: ["id": id]
        )
        try validate(responseCode: response.code)
        return response.isSub ?? false
    }

    func setAlbumSubscribed(id: Int, isSubscribed: Bool) async throws {
        let path = isSubscribed ? "/api/album/sub" : "/api/album/unsub"
        let response: APIStatusResponse = try await client.weapi(
            path,
            data: ["id": id]
        )
        try validate(responseCode: response.code, message: response.message)
    }

    func subscribedAlbums(limit: Int = 2_000) async throws -> [Album] {
        // QQ 移植：QQ 音乐网页协议暂无“已收藏专辑”列表接口；歌手/专辑
        // 订阅状态可单查（albumSubscribed(mid:)），列表聚合待后续接入。
        return []
    }
    func artist(id: Int) async throws -> (Artist, [Song], [Album]) {
        let detail: ArtistDetailResponse = try await client.eapi("/api/v1/artist/\(id)")
        let albums: ArtistAlbumsResponse = try await client.eapi(
            "/api/artist/albums/\(id)",
            data: ["limit": 100, "offset": 0, "total": true]
        )
        return (detail.artist, detail.hotSongs, albums.hotAlbums)
    }

    func subscribedArtists(limit: Int = 2_000) async throws -> [Artist] {
        // QQ 移植：QQ 音乐网页协议暂无“已收藏歌手”列表接口；待后续接入。
        return []
    }
    func setArtistFollowed(id: Int, isFollowed: Bool) async throws {
        let path = isFollowed ? "/api/artist/sub" : "/api/artist/unsub"
        let data: [String: Any] = [
            "artistId": id,
            "artistIds": "[\(id)]",
        ]
        let response: APIStatusResponse
        do {
            // Mirrors @neteaseapireborn/api/module/artist_sub.js.
            response = try await client.weapi(path, data: data)
        } catch is CancellationError {
            throw CancellationError()
        } catch APIError.emptyResponse {
            response = try await client.eapi(
                path,
                data: data,
                authenticated: true
            )
        }
        try validate(responseCode: response.code, message: response.message)
    }

    func songDetails(ids: [Int]) async throws -> [Song] {
        // QQ 移植：QQ 详情接口按 songmid 查询，纯 songid 无法反查；
        // QQ 路径的曲目（搜索/歌单/收藏）均已在列表响应里携带完整字段，
        // 无需二次详情刷新。本地/异源曲目保持原样。
        return []
    }
    func songDetailsCollection(
        ids: [Int],
        prefetched: [Song] = []
    ) async throws -> [Song] {
        guard !ids.isEmpty else { return [] }

        var detailsByID = Dictionary(
            prefetched.map { ($0.id, $0) },
            uniquingKeysWith: { first, _ in first }
        )
        let missingIDs = ids.filter { detailsByID[$0] == nil }

        for start in stride(from: 0, to: missingIDs.count, by: 100) {
            try Task.checkCancellation()
            let end = min(start + 100, missingIDs.count)
            for song in try await songDetails(
                ids: Array(missingIDs[start..<end])
            ) {
                detailsByID[song.id] = song
            }
        }

        return ids.compactMap { detailsByID[$0] }
    }

    func audioMatches(
        fingerprint: String,
        duration: Int
    ) async throws -> [AudioMatchCandidate] {
        guard !fingerprint.isEmpty,
              (1...15).contains(duration),
              let encodedFingerprint = fingerprint.addingPercentEncoding(
                withAllowedCharacters: Self.audioMatchQueryValueAllowed
              ) else {
            throw APIError.requestEncoding
        }

        // Mirrors @neteaseapireborn/api/module/audio_match.js exactly:
        // this is NetEase's original public matcher, not a proxy route.
        var components = URLComponents(
            string: "https://interface.music.163.com/api/music/audio/match"
        )
        components?.percentEncodedQuery = [
            "sessionId=0123456789abcdef",
            "algorithmCode=shazam_v2",
            "duration=\(duration)",
            "rawdata=\(encodedFingerprint)",
            "times=1",
            "decrypt=1",
        ].joined(separator: "&")
        guard let url = components?.url else {
            throw APIError.requestEncoding
        }

        let response: AudioMatchResponse = try await client.get(url)
        try validate(responseCode: response.code)
        return response.data?.result ?? []
    }

    func songDetailsPage(
        ids: [Int],
        offset: Int,
        limit: Int = 100
    ) async throws -> SongCollectionPage {
        // QQ 移植：收藏路径命中缓存时直接分页供给。
        if ids.contains(where: { qqFavoriteSongsByID[$0] != nil }) {
            let start = min(max(offset, 0), ids.count)
            let end = min(start + min(max(limit, 1), 100), ids.count)
            let pageIDs = Array(ids[start..<end])
            let songs = pageIDs.compactMap { qqFavoriteSongsByID[$0] }
                .map(QQMusicAdapter.song)
            return SongCollectionPage(
                songs: songs,
                nextOffset: end,
                totalCount: ids.count
            )
        }
        let start = min(max(offset, 0), ids.count)
        let end = min(start + min(max(limit, 1), 100), ids.count)
        let pageIDs = Array(ids[start..<end])
        guard !pageIDs.isEmpty else {
            return SongCollectionPage(
                songs: [],
                nextOffset: end,
                totalCount: ids.count
            )
        }

        let details = try await songDetails(ids: pageIDs)
        var detailsByID: [Int: Song] = [:]
        for song in details {
            detailsByID[song.id] = song
        }
        return SongCollectionPage(
            songs: pageIDs.compactMap { detailsByID[$0] },
            nextOffset: end,
            totalCount: ids.count
        )
    }

    func songComments(
        id: Int,
        offset: Int = 0,
        limit: Int = 20,
        beforeTime: Int64 = 0
    ) async throws -> SongCommentsResponse {
        let path = "/api/v1/resource/comments/R_SO_4_\(id)"
        let data: [String: Any] = [
            "rid": id,
            "limit": limit,
            "offset": offset,
            "beforeTime": beforeTime,
        ]
        let response: SongCommentsResponse
        do {
            // @neteaseapireborn/api 对该路由使用 weapi。
            response = try await client.weapi(path, data: data)
        } catch is CancellationError {
            throw CancellationError()
        } catch APIError.emptyResponse {
            // CFNetwork 请求部分网易云 weapi 路由时会得到 HTTP 200 空包；
            // 保留完全相同的原始路由和参数，仅切换到其支持的 eapi 传输。
            response = try await client.eapi(path, data: data)
        }
        try validate(responseCode: response.code)
        return response
    }

    func songCommentReplies(
        songID: Int,
        parentCommentID: Int64,
        time: Int64 = -1,
        limit: Int = 20
    ) async throws -> SongCommentFloorResponse {
        let path = "/api/resource/comment/floor/get"
        let data: [String: Any] = [
            "parentCommentId": parentCommentID,
            "threadId": "R_SO_4_\(songID)",
            "time": time,
            "limit": limit,
        ]
        let response: SongCommentFloorResponse
        do {
            // @neteaseapireborn/api/module/comment_floor.js 使用同一路由和 weapi 参数。
            response = try await client.weapi(path, data: data)
        } catch is CancellationError {
            throw CancellationError()
        } catch APIError.emptyResponse {
            response = try await client.eapi(path, data: data)
        }
        try validate(responseCode: response.code)
        return response
    }

    func playbackSource(id: Int) async throws -> PlaybackSource {
        try await playbackSource(
            id: id,
            quality: settings.quality,
            availability: .unknown
        )
    }

    func playbackSource(for song: Song) async throws -> PlaybackSource {
        // QQ 移植：带 songmid 的曲目走 vkey（会员档位与降档由协议层处理）。
        if let songmid = song.qqMid {
            return try await qqPlaybackSource(
                songmid: songmid,
                mediaMid: song.qqMediaMid,
                quality: settings.quality
            )
        }
        return try await playbackSource(
            id: song.id,
            quality: settings.quality,
            availability: song.audioAvailability
        )
    }

    /// QQ vkey 播放地址（对齐 Coda：refusal 直接抛出，由播放层展示原因）。
    private func qqPlaybackSource(
        songmid: String,
        mediaMid: String?,
        quality: MusicQuality
    ) async throws -> PlaybackSource {
        let answer = try await QQMusicService.shared.playback(
            songmid: songmid,
            mediaMid: mediaMid,
            quality: QQMusicAdapter.qqQuality(for: quality)
        )
        guard let result = answer.result,
              let source = QQMusicAdapter.playbackSource(from: result) else {
            if let refusal = answer.refusal {
                throw refusal
            }
            throw APIError.noPlayableSource
        }
        return source
    }

    private func playbackSource(
        id: Int,
        quality: MusicQuality,
        availability: SongAudioAvailability
    ) async throws -> PlaybackSource {
        do {
            for candidate in quality.playbackCandidates(
                for: availability
            ) {
                do {
                    return try await requestPlaybackSource(
                        id: id,
                        quality: candidate
                    )
                } catch is CancellationError {
                    throw CancellationError()
                } catch APIError.noPlayableSource {
                    continue
                }
            }
            throw APIError.noPlayableSource
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            // YesPlayMusic 在未登录时使用网易云官方外链。iOS 先尝试上面的
            // HTTPS 化原始音源，仅在失败时保留这个官方兜底，避免静默卡在 00:00。
            guard settings.cookie.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                  let url = URL(string: "https://music.163.com/song/media/outer/url?id=\(id)") else {
                throw error
            }
            return PlaybackSource(
                url: url,
                bitrate: nil,
                format: "mp3",
                quality: nil
            )
        }
    }

    private func requestPlaybackSource(
        id: Int,
        quality: MusicQuality
    ) async throws -> PlaybackSource {
        // Mirrors @neteaseapireborn/api/module/song_url_v1.js.
        var data: [String: Any] = [
            "ids": "[\(id)]",
            "level": quality.apiLevel,
            "encodeType": "flac",
        ]
        if quality.requiresImmersiveType {
            data["immerseType"] = "c51"
        }
        let response: SongURLResponse = try await client.eapi(
            "/api/song/enhance/player/url/v1",
            data: data
        )
        guard let source = response.data.first(where: { $0.id == id }),
              let string = source.url,
              let url = securePlaybackURL(from: string) else {
            throw APIError.noPlayableSource
        }
        return PlaybackSource(
            url: url,
            bitrate: source.bitrate,
            format: source.format,
            quality: source.level.flatMap(MusicQuality.init(apiLevel:))
        )
    }

    func downloadSource(
        for song: Song,
        quality: MusicQuality
    ) async throws -> PlaybackSource {
        do {
            for candidate in quality.playbackCandidates(
                for: song.audioAvailability
            ) {
                do {
                    return try await requestDownloadSource(
                        id: song.id,
                        quality: candidate
                    )
                } catch is CancellationError {
                    throw CancellationError()
                } catch APIError.noPlayableSource {
                    continue
                }
            }
            throw APIError.noPlayableSource
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            // The dedicated download route can require account privileges.
            // The reference player caches the original player URL as its
            // compatibility path, so preserve that behavior here as well.
            return try await playbackSource(
                id: song.id,
                quality: quality,
                availability: song.audioAvailability
            )
        }
    }

    private func requestDownloadSource(
        id: Int,
        quality: MusicQuality
    ) async throws -> PlaybackSource {
        // Mirrors @neteaseapireborn/api/module/song_download_url_v1.js.
        var data: [String: Any] = [
            "id": id,
            "level": quality.apiLevel,
        ]
        if quality.requiresImmersiveType {
            data["immerseType"] = "c51"
        }
        let response: SongDownloadURLResponse = try await client.eapi(
            "/api/song/enhance/download/url/v1",
            data: data
        )
        guard let source = response.data,
              source.id == id,
              source.freeTrialInfo == nil,
              let string = source.url,
              let url = securePlaybackURL(from: string) else {
            throw APIError.noPlayableSource
        }
        return PlaybackSource(
            url: url,
            bitrate: source.bitrate,
            format: source.format,
            quality: source.level.flatMap(MusicQuality.init(apiLevel:))
        )
    }

    func songURL(id: Int) async throws -> URL {
        try await playbackSource(id: id).url
    }

    func search(_ keywords: String, kind: SearchKind, limit: Int = 30) async throws -> SearchPayload {
        // QQ 移植：soso 搜索按类型分路；QQ 无播客搜索。
        let qq = QQMusicService.shared
        switch kind {
        case .songs:
            return SearchPayload(
                songs: try await qq.searchSongs(keyword: keywords, limit: limit).map(QQMusicAdapter.song),
                albums: nil, artists: nil, playlists: nil, podcasts: nil
            )
        case .albums:
            return SearchPayload(
                songs: nil,
                albums: try await qq.searchAlbums(keyword: keywords, limit: limit).map(QQMusicAdapter.album),
                artists: nil, playlists: nil, podcasts: nil
            )
        case .artists:
            return SearchPayload(
                songs: nil, albums: nil,
                artists: try await qq.searchArtists(keyword: keywords, limit: limit).map(QQMusicAdapter.artist),
                playlists: nil, podcasts: nil
            )
        case .playlists:
            let page = try await qq.catalogSearch(
                keyword: keywords,
                type: .playlists,
                limit: limit,
                offset: 0
            )
            return SearchPayload(
                songs: nil, albums: nil, artists: nil,
                playlists: page.playlists.map(QQMusicAdapter.playlist),
                podcasts: nil
            )
        case .podcasts:
            return SearchPayload(songs: nil, albums: nil, artists: nil, playlists: nil, podcasts: nil)
        }
    }

    func dailySongs(afresh: Bool = false) async throws -> [Song] {
        let path = "/api/v3/discovery/recommend/songs"
        let data: [String: Any] = afresh ? ["afresh": true] : [:]
        let response: DailySongsResponse
        do {
            response = try await client.eapi(path, data: data)
        } catch is CancellationError {
            throw CancellationError()
        } catch APIError.emptyResponse {
            response = try await client.weapi(path, data: data)
        }
        return response.data.dailySongs
    }

    func similarSongs(id: Int, limit: Int = 50) async throws -> [Song] {
        let path = "/api/v1/discovery/simiSong"
        let data: [String: Any] = [
            "songid": id,
            "limit": limit,
            "offset": 0,
        ]
        let response: SimilarSongsResponse
        do {
            // Mirrors @neteaseapireborn/api/module/simi_song.js.
            response = try await client.weapi(path, data: data)
        } catch is CancellationError {
            throw CancellationError()
        } catch APIError.emptyResponse {
            // NetEase occasionally replies to the web transport with an
            // HTTP 200 and no body. Keep the original route and parameters,
            // changing only the transport for the retry.
            response = try await client.eapi(
                path,
                data: data,
                authenticated: true
            )
        }
        return response.songs
    }

    func lyrics(id: Int) async throws -> [LyricLine] {
        let payload = try await neteaseLyrics(id: id)
        return LyricParser.parse(
            yrc: payload.yrc ?? "",
            lrc: payload.lrc ?? "",
            translatedYRC: payload.translatedYRC ?? "",
            translatedLRC: payload.translatedLRC ?? "",
            romanizedYRC: payload.romanizedYRC ?? "",
            romanizedLRC: payload.romanizedLRC ?? ""
        )
    }

    func neteaseLyrics(id: Int) async throws -> NeteaseLyricPayload {
        do {
            let response: LyricResponse = try await client.eapi(
                "/api/song/lyric/v1",
                data: [
                    "id": id,
                    "cp": false,
                    "tv": 0,
                    "lv": 0,
                    "rv": 0,
                    "kv": 0,
                    "yv": 0,
                    "ytv": 0,
                    "yrv": 0,
                ]
            )
            return NeteaseLyricPayload(
                yrc: response.yrc?.lyric,
                lrc: response.lrc?.lyric,
                translatedYRC: response.ytlrc?.lyric,
                translatedLRC: response.tlyric?.lyric,
                romanizedYRC: response.yromalrc?.lyric,
                romanizedLRC: response.romalrc?.lyric,
                isPureMusic: response.pureMusic == true
            )
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            // Keep line-synced lyrics available when the newer YRC route is
            // temporarily unavailable for a region or catalog item.
            let response: LyricResponse = try await client.eapi(
                "/api/song/lyric",
                data: ["id": id, "tv": -1, "lv": -1, "rv": -1, "kv": -1, "_nmclfl": 1]
            )
            return NeteaseLyricPayload(
                yrc: nil,
                lrc: response.lrc?.lyric,
                translatedYRC: nil,
                translatedLRC: response.tlyric?.lyric,
                romanizedYRC: nil,
                romanizedLRC: response.romalrc?.lyric,
                isPureMusic: response.pureMusic == true
            )
        }
    }

    func accountProfile() async throws -> AccountProfile {
        // QQ 移植：昵称/头像走 GetHomepageHeader；id 取登录态 uin。
        let auth = QQMusicAuthStore.shared
        guard auth.isLoggedIn else { throw APIError.notLoggedIn }
        let header = try await QQMusicService.shared.loginProfileHeader()
        let uin = Int(auth.uin) ?? 0
        let playlists = (try? await QQMusicService.shared.userPlaylists(uin: auth.uin)) ?? []
        return AccountProfile(
            id: uin,
            nickname: header.name,
            avatarURLString: header.avatar,
            backgroundURLString: nil,
            signature: nil,
            follows: nil,
            followeds: nil,
            eventCount: nil,
            playlistCount: playlists.count,
            playlistBeSubscribedCount: nil
        )
    }

    func userDetail(userID: Int) async throws -> AccountDetail {
        // QQ 移植：QQ 无独立扩展资料接口；level/listenSongs 无对应数据。
        let profile = try await accountProfile()
        return AccountDetail(profile: profile, level: 0, listenSongs: 0, createDays: nil)
    }
    func likedSongIDs(
        userID: Int,
        likedPlaylistID: Int? = nil
    ) async throws -> [Int] {
        // QQ 移植：收藏歌曲按 songid 集合返回；完整 QQSong 就地缓存，
        // 供 songDetailsPage 分页供给（QQ 无 songid 批量详情接口）。
        guard QQMusicAuthStore.shared.isLoggedIn else { return [] }
        let songs = try await QQMusicService.shared.favoriteSongs(limit: 0)
        qqFavoriteSongsByID = Dictionary(
            uniqueKeysWithValues: songs.map { ($0.id, $0) }
        )
        return songs.map(\.id)
    }

    /// QQ 收藏曲目缓存（likedSongIDs 全量拉取，songDetailsPage 分页消费）。
    private var qqFavoriteSongsByID: [Int: QQSong] = [:]
    func userPlaylists(userID: Int, limit: Int = 2_000) async throws -> [Playlist] {
        // QQ 移植：自建 + 收藏歌单（含“我喜欢”占位）。
        let uin = String(userID)
        return try await QQMusicService.shared.userPlaylists(uin: uin)
            .map(QQMusicAdapter.playlist)
    }
    func recentSongs(limit: Int = 100) async throws -> [Song] {
        let path = "/api/play-record/song/list"
        let data: [String: Any] = ["limit": limit]
        let response: RecentSongsResponse
        do {
            // Mirrors @neteaseapireborn/api/module/record_recent_song.js.
            response = try await client.weapi(path, data: data)
        } catch is CancellationError {
            throw CancellationError()
        } catch APIError.emptyResponse {
            // CFNetwork may receive an HTTP 200 empty body from this weapi
            // route. Keep its original route and parameters, changing only
            // to the authenticated eapi transport for compatibility.
            response = try await client.eapi(path, data: data, authenticated: true)
        }
        try validate(responseCode: response.code, message: response.message)
        return response.data?.list.compactMap(\.data) ?? []
    }

    func cloudSongs(limit: Int = 200, offset: Int = 0) async throws -> CloudMusicPage {
        let path = "/api/v1/cloud/get"
        let data: [String: Any] = ["limit": limit, "offset": offset]
        let response: CloudMusicPage
        do {
            response = try await client.weapi(path, data: data)
        } catch is CancellationError {
            throw CancellationError()
        } catch APIError.emptyResponse {
            // This authenticated weapi route can return HTTP 200 with an empty
            // body to CFNetwork. Keep the original route and parameters and
            // use its supported eapi transport, matching the other library
            // compatibility fallbacks in this client.
            response = try await client.eapi(path, data: data, authenticated: true)
        }
        try validate(responseCode: response.code)
        return response
    }

    func deleteCloudSong(id: Int) async throws {
        let path = "/api/cloud/del"
        let data: [String: Any] = ["songIds": [id]]
        let response: APIStatusResponse
        do {
            response = try await client.weapi(path, data: data)
        } catch is CancellationError {
            throw CancellationError()
        } catch APIError.emptyResponse {
            response = try await client.eapi(path, data: data, authenticated: true)
        }
        try validate(responseCode: response.code, message: response.message)
    }

    func uploadCloudSong(fileAt url: URL) async throws {
        let file = try await CloudUploadFile.prepare(from: url)
        let bitrate = 999_000

        // Mirrors @neteaseapireborn/api/module/cloud.js: the upload check and
        // metadata registration use the default eapi transport.
        let check: CloudUploadCheckResponse = try await client.eapi(
            "/api/cloud/upload/check",
            data: [
                "bitrate": String(bitrate),
                "ext": "",
                "length": file.size,
                "md5": file.md5,
                "songId": "0",
                "version": 1,
            ],
            authenticated: true
        )
        try validate(responseCode: check.code, message: check.message)

        let metadataToken: CloudNOSTokenResponse = try await client.eapi(
            "/api/nos/token/alloc",
            data: [
                "bucket": "",
                "ext": file.fileExtension,
                "filename": file.normalizedStem,
                "local": false,
                "nos_product": 3,
                "type": "audio",
                "md5": file.md5,
            ],
            authenticated: true
        )
        try validate(responseCode: metadataToken.code, message: metadataToken.message)

        if check.needUpload {
            let bucket = "jd-musicrep-privatecloud-audio-public"
            // songUpload.js deliberately obtains a separate weapi token for
            // the NOS transfer while retaining the eapi resourceId above.
            let tokenPath = "/api/nos/token/alloc"
            let tokenData: [String: Any] = [
                "bucket": bucket,
                "ext": file.fileExtension,
                "filename": file.normalizedStem,
                "local": false,
                "nos_product": 3,
                "type": "audio",
                "md5": file.md5,
            ]
            let uploadToken: CloudNOSTokenResponse
            do {
                uploadToken = try await client.weapi(tokenPath, data: tokenData)
            } catch is CancellationError {
                throw CancellationError()
            } catch APIError.emptyResponse {
                uploadToken = try await client.eapi(
                    tokenPath,
                    data: tokenData,
                    authenticated: true
                )
            }
            try validate(responseCode: uploadToken.code, message: uploadToken.message)
            try await client.uploadToNOS(
                fileURL: file.url,
                bucket: bucket,
                objectKey: uploadToken.result.objectKey,
                token: uploadToken.result.token,
                md5: file.md5,
                fileSize: file.size
            )
        }

        let uploadInfo: CloudUploadInfoResponse = try await client.eapi(
            "/api/upload/cloud/info/v2",
            data: [
                "md5": file.md5,
                "songid": check.songID,
                "filename": file.filename,
                "song": file.songName,
                "album": file.album,
                "artist": file.artist,
                "bitrate": String(bitrate),
                "resourceId": metadataToken.result.resourceID,
            ],
            authenticated: true
        )
        try validate(responseCode: uploadInfo.code, message: uploadInfo.message)

        let publish: APIStatusResponse = try await client.eapi(
            "/api/cloud/pub/v2",
            data: ["songid": uploadInfo.songID],
            authenticated: true
        )
        try validate(responseCode: publish.code, message: publish.message)
    }

    func recordRecentPlayback(songID: Int, sourceID: Int) async throws {
        try await submitPlaybackLog(
            action: "startplay",
            fields: [
                "id": String(songID),
                "type": "song",
                "mainsite": "1",
                "mainsiteWeb": "1",
                "content": "id=\(sourceID)",
            ]
        )
    }

    func recordPlaybackDuration(songID: Int, sourceID: Int, time: Int) async throws {
        try await submitPlaybackLog(
            action: "play",
            fields: [
                "download": 0,
                "end": "playend",
                "id": String(songID),
                "sourceId": String(sourceID),
                "time": String(max(time, 0)),
                "type": "song",
                "wifi": 0,
                "source": "list",
                "mainsite": "1",
                "mainsiteWeb": "1",
                "content": "id=\(sourceID)",
            ]
        )
    }

    private func submitPlaybackLog(
        action: String,
        fields: [String: Any]
    ) async throws {
        let logs: [[String: Any]] = [["action": action, "json": fields]]
        let logsData = try JSONSerialization.data(withJSONObject: logs)
        guard let logsJSON = String(data: logsData, encoding: .utf8) else {
            throw APIError.requestEncoding
        }
        // The current upstream implementation posts both `startplay` and
        // `play` events to the original client-log endpoint using eapi and an
        // OSX client cookie. `startplay` feeds /api/play-record/song/list;
        // `play` carries the elapsed listening time.
        let response: APIStatusResponse = try await client.eapi(
            "/api/feedback/weblog",
            data: ["logs": logsJSON],
            authenticated: true,
            domain: "https://clientlog.music.163.com",
            cookieOS: "osx"
        )
        try validate(responseCode: response.code, message: response.message)
    }

    func setSongLiked(song: Song, isLiked: Bool) async throws {
        // QQ 移植：收藏走 201 收藏夹；songmid 缺失时（本地/异源曲目）拒绝。
        guard let songmid = song.qqMid else {
            throw APIError.noPlayableSource
        }
        try await QQMusicService.shared.like(
            songID: song.id,
            songmid: songmid,
            liked: isLiked
        )
    }
    func setPlaylistSubscribed(id: Int, isSubscribed: Bool) async throws {
        var data: [String: Any] = ["id": id]
        if isSubscribed {
            data["checkToken"] = NeteaseDirectClient.checkToken
        }
        let path = isSubscribed ? "/api/playlist/subscribe" : "/api/playlist/unsubscribe"
        let response: APIStatusResponse = try await client.eapi(
            path,
            data: data,
            requiresCheckToken: true,
            authenticated: true
        )
        try validate(responseCode: response.code, message: response.message)
    }

    func addSong(id: Int, toPlaylistID playlistID: Int) async throws {
        try await manipulatePlaylistTrack(id: id, playlistID: playlistID, operation: "add")
    }

    func validate(responseCode: Int, message: String? = nil) throws {
        guard (200..<300).contains(responseCode) else {
            throw APIError.server(
                statusCode: responseCode,
                message: message ?? L10n.string("ui.error.api.operation_incomplete")
            )
        }
    }

    private func securePlaybackURL(from source: String) -> URL? {
        guard var components = URLComponents(string: source) else { return nil }
        if components.scheme?.lowercased() == "http" {
            components.scheme = "https"
        }
        return components.url
    }

    private static let audioMatchQueryValueAllowed: CharacterSet = {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-_.!~*'()")
        return allowed
    }()
}
