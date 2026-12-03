import CryptoKit
import Foundation

/// QQ 协议层模型 → MeloX 展示模型的映射（QQ 数据经 NeteaseAPI 门面进入应用）。
///
/// id 语义：
/// - Song.id = QQ 数字 songid（正数）；
/// - Artist/Album 的 QQ 主键是字符串 mid，转稳定负数 Int（SHA256 前缀方案，
///   与 MusicSourceTrackID 一致），避免与数字 songid 撞车；
/// - Playlist.id = dissid（数字，正数；“我的喜欢”占位 -201）。
enum QQMusicAdapter {
    /// QQ 字符串 mid → 稳定负数 Int id。
    static func stableID(forMid mid: String) -> Int {
        let digest = SHA256.hash(data: Data(mid.utf8))
        let prefix = digest.prefix(7).reduce(0) { ($0 << 8) | Int($1) }
        return -1 - prefix
    }

    // MARK: - 曲目

    static func song(_ qq: QQSong) -> Song {
        Song(
            id: qq.id,
            name: QQMusicText.decoded(qq.name),
            artists: artists(from: qq),
            album: albumName(qq.album, mid: qq.qqAlbumMID, coverURL: qq.coverURL),
            durationMS: Int((qq.duration * 1_000).rounded()),
            fee: qq.fee,
            musicVideoID: nil,
            qqMid: qq.qqMid,
            qqMediaMid: qq.qqMediaMid
        )
    }

    /// QQ 协议层的艺人信息：优先用带 mid 的引用列表，其次拆 " / " 连接串。
    /// 名字统一反转义（HTML 实体在部分接口出现），并以其参与稳定 id 构造，
    /// 保证明文/编码两种来源得到同一个 Artist id。
    static func artists(from qq: QQSong) -> [Artist] {
        if let references = qq.qqArtistReferences, !references.isEmpty {
            return references.map(artist)
        }
        let names = qq.artists
            .split(separator: "/")
            .map { QQMusicText.decoded($0.trimmingCharacters(in: .whitespacesAndNewlines)) }
            .filter { !$0.isEmpty }
        guard !names.isEmpty else { return [] }
        return names.map { name in
            Artist(
                id: stableID(forMid: "qq-name-\(name)"),
                name: name,
                qqMid: nil
            )
        }
    }

    static func artist(_ qq: QQArtist) -> Artist {
        Artist(
            id: stableID(forMid: qq.id),
            name: QQMusicText.decoded(qq.name),
            picURL: qq.coverURL?.absoluteString,
            avatarURL: nil,
            qqMid: qq.id
        )
    }

    /// QQ 曲目的专辑字段只有名称（与可选 albummid/封面 URL），构造轻量 Album。
    /// 封面必须传入：播放页大图、取色与歌单曲目行缩略图都依赖 `Album.picURL`。
    static func albumName(_ name: String, mid: String?, coverURL: URL? = nil) -> Album? {
        let trimmed = QQMusicText.decoded(
            name.trimmingCharacters(in: .whitespacesAndNewlines)
        )
        guard !trimmed.isEmpty else { return nil }
        return Album(
            id: mid.map(stableID(forMid:)) ?? 0,
            name: trimmed,
            picURL: coverURL?.absoluteString,
            qqMid: mid
        )
    }

    static func album(_ qq: QQAlbum) -> Album {
        let artistName = QQMusicText.decoded(qq.artistName)
        return Album(
            id: stableID(forMid: qq.id),
            name: QQMusicText.decoded(qq.name),
            picURL: qq.coverURL?.absoluteString,
            artists: [Artist(id: stableID(forMid: "qq-name-\(artistName)"), name: artistName)],
            size: qq.trackCount,
            type: qq.releaseType,
            qqMid: qq.id
        )
    }

    // MARK: - 歌单

    static func playlist(_ qq: QQPlaylist) -> Playlist {
        Playlist(
            id: qq.id,
            name: QQMusicText.decoded(qq.name),
            coverURLString: qq.coverURL?.absoluteString,
            playlistDescription: nil,
            trackCount: qq.trackCount,
            playCount: 0,
            creator: nil,
            subscribed: qq.isSubscribed ?? false,
            qqDirectoryID: qq.qqDirectoryID
        )
    }

    // MARK: - 音质映射

    /// MeloX 请求音质 → QQ 请求档位（jyeffect/sky/jymaster 无 QQ 对应，取最高可用档）。
    static func qqQuality(for quality: MusicQuality) -> QQMusicQuality {
        switch quality {
        case .standard: return .standard
        case .high, .highDefinitionSurround, .immersiveSurround: return .exhigh
        case .lossless: return .lossless
        case .hiResolution, .ultraClearMaster: return .hires
        }
    }

    /// QQ 实测档位 → MeloX 音质。
    static func meloxQuality(_ tier: QQMusicAudioQuality?) -> MusicQuality? {
        switch tier {
        case .standard: return .standard
        case .higher, .exhigh: return .high
        case .lossless: return .lossless
        case .hires: return .hiResolution
        case .jyeffect: return .highDefinitionSurround
        case .sky: return .immersiveSurround
        case .jymaster: return .ultraClearMaster
        case nil: return nil
        }
    }

    /// QQ BR 前缀 → MeloX 音质。
    static func meloxQuality(forBR br: String) -> MusicQuality? {
        switch br {
        case "M500", "C400": return .standard
        case "M800": return .high
        case "F000": return .lossless
        case "RS01": return .hiResolution
        default: return nil
        }
    }

    /// BR 前缀 → 码率量级（决定 PlaybackSource 的缓冲档）。
    static func approximateBitrate(forBR br: String) -> Int? {
        switch br {
        case "M500", "C400": return 128_000
        case "M800": return 320_000
        case "F000": return 1_000_000
        case "RS01": return 2_000_000
        default: return nil
        }
    }

    // MARK: - 播放源

    /// vkey 结果 → MeloX 播放源。QQ CDN 直链无需请求头。
    static func playbackSource(from result: QQMusicService.SongURLResult) -> PlaybackSource? {
        guard let url = URL(string: result.url) else { return nil }
        let tier = result.quality
        return PlaybackSource(
            url: url,
            bitrate: approximateBitrate(forBR: result.br),
            format: format(forBR: result.br),
            quality: meloxQuality(tier) ?? meloxQuality(forBR: result.br)
        )
    }

    static func format(forBR br: String) -> String? {
        switch br {
        case "M500", "M800": return "mp3"
        case "C400": return "m4a"
        case "F000": return "flac"
        case "RS01": return "flac"
        default: return nil
        }
    }
}
