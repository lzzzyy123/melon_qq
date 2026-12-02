import Testing
import Foundation
@testable import MeloXIOSModelChecks

/// QQMusicAdapter 映射正确性（iOS 树真实模型 + 协议层同模块编译）。
/// Desktop 树的适配器文件为同文本拷贝，无需重复测试。
@Suite struct QQMusicAdapterMappingTests {

    // MARK: - 曲目

    @Test func songMapsQQSongToMeloXModel() {
        let qq = QQSong(
            id: 4_254_251,
            name: "晴天",
            artists: "周杰伦",
            album: "叶惠美",
            coverURL: URL(string: "https://y.gtimg.cn/music/photo_new/T002R300x300M000.jpg"),
            duration: 269,
            qqMid: "0039MnYb0qxYhV",
            qqMediaMid: "0039MnYb0qxYhV",
            qqAlbumMID: "003j6cIv1cyDg1",
            qqArtistReferences: [
                QQArtist(id: "0025NhlN2yWrPz", name: "周杰伦", coverURL: nil)
            ],
            fee: 0
        )
        let song = QQMusicAdapter.song(qq)
        #expect(song.id == 4_254_251)
        #expect(song.name == "晴天")
        #expect(song.qqMid == "0039MnYb0qxYhV")
        #expect(song.qqMediaMid == "0039MnYb0qxYhV")
        #expect(song.durationMS == 269_000)
        #expect(song.fee == 0)
        #expect(song.artists.count == 1)
        #expect(song.artists.first?.name == "周杰伦")
        #expect(song.artists.first?.qqMid == "0025NhlN2yWrPz")
        #expect(song.artists.first?.id == QQMusicAdapter.stableID(forMid: "0025NhlN2yWrPz"))
        #expect(song.album?.name == "叶惠美")
        #expect(song.album?.qqMid == "003j6cIv1cyDg1")
        #expect(song.album?.id == QQMusicAdapter.stableID(forMid: "003j6cIv1cyDg1"))
    }

    @Test func songSplitsJoinedArtistNamesWhenReferencesMissing() {
        let qq = QQSong(
            id: 1,
            name: "测试",
            artists: "歌手A / 歌手B /  歌手C",
            album: "",
            coverURL: nil,
            duration: 100
        )
        let artists = QQMusicAdapter.artists(from: qq)
        #expect(artists.map(\.name) == ["歌手A", "歌手B", "歌手C"])
        #expect(artists.allSatisfy { $0.qqMid == nil })
        // 拆名路径的 id 必须稳定（"qq-name-<名>" 派生）。
        #expect(artists.first?.id == QQMusicAdapter.stableID(forMid: "qq-name-歌手A"))
    }

    @Test func songRoundTripsQQFieldsThroughCodable() throws {
        let qq = QQSong(
            id: 77,
            name: "Round Trip",
            artists: "A",
            album: "B",
            coverURL: nil,
            duration: 12,
            qqMid: "mid-77",
            qqMediaMid: "media-77"
        )
        let original = QQMusicAdapter.song(qq)
        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(Song.self, from: data)
        #expect(decoded.qqMid == "mid-77")
        #expect(decoded.qqMediaMid == "media-77")
        #expect(decoded.id == 77)
    }

    // MARK: - 稳定 id

    @Test func stableIDIsDeterministicNegativeAndDistinct() {
        let a = QQMusicAdapter.stableID(forMid: "0039MnYb0qxYhV")
        #expect(a == QQMusicAdapter.stableID(forMid: "0039MnYb0qxYhV"))
        #expect(a < 0)
        let b = QQMusicAdapter.stableID(forMid: "different-mid")
        #expect(a != b)
        // 与 QQ 正数 songid 空间隔离。
        #expect(![a, b].contains(where: { $0 > 0 }))
    }

    // MARK: - 歌手 / 专辑

    @Test func artistMappingCarriesMidAndStableID() {
        let qq = QQArtist(id: "0025NhlN2yWrPz", name: "周杰伦", coverURL: URL(string: "https://y.gtimg.cn/music/photo_new/T001R300x300M000.jpg"))
        let artist = QQMusicAdapter.artist(qq)
        #expect(artist.id == QQMusicAdapter.stableID(forMid: "0025NhlN2yWrPz"))
        #expect(artist.name == "周杰伦")
        #expect(artist.qqMid == "0025NhlN2yWrPz")
    }

    @Test func albumNameRequiresNonEmptyName() {
        #expect(QQMusicAdapter.albumName("  ", mid: "mid") == nil)
        let album = QQMusicAdapter.albumName("叶惠美", mid: "003j6cIv1cyDg1")
        #expect(album?.name == "叶惠美")
        #expect(album?.qqMid == "003j6cIv1cyDg1")
        let fallback = QQMusicAdapter.albumName("叶惠美", mid: nil)
        #expect(fallback?.id == 0)
    }

    @Test func albumMappingDerivesArtistAndCount() {
        let qq = QQAlbum(
            id: "003j6cIv1cyDg1",
            name: "叶惠美",
            artistName: "周杰伦",
            coverURL: nil,
            trackCount: 10,
            releaseType: "专辑"
        )
        let album = QQMusicAdapter.album(qq)
        #expect(album.id == QQMusicAdapter.stableID(forMid: "003j6cIv1cyDg1"))
        #expect(album.name == "叶惠美")
        #expect(album.size == 10)
        #expect(album.qqMid == "003j6cIv1cyDg1")
        #expect(album.artists.first?.name == "周杰伦")
    }

    // MARK: - 歌单

    @Test func playlistMappingCarriesDirectoryIDAndCodableRoundTrip() throws {
        var qq = QQPlaylist(id: 7_369_867_159, name: "每日推荐", coverURL: nil, trackCount: 30)
        qq.qqDirectoryID = 51
        qq.isSubscribed = false
        let playlist = QQMusicAdapter.playlist(qq)
        #expect(playlist.id == 7_369_867_159)
        #expect(playlist.trackCount == 30)
        #expect(playlist.qqDirectoryID == 51)
        let data = try JSONEncoder().encode(playlist)
        let decoded = try JSONDecoder().decode(Playlist.self, from: data)
        #expect(decoded.qqDirectoryID == 51)
        #expect(decoded.id == 7_369_867_159)
    }

    // MARK: - 音质映射

    @Test func qualityRequestMappingCoversAllTiers() {
        #expect(QQMusicAdapter.qqQuality(for: .standard) == .standard)
        #expect(QQMusicAdapter.qqQuality(for: .high) == .exhigh)
        #expect(QQMusicAdapter.qqQuality(for: .highDefinitionSurround) == .exhigh)
        #expect(QQMusicAdapter.qqQuality(for: .immersiveSurround) == .exhigh)
        #expect(QQMusicAdapter.qqQuality(for: .lossless) == .lossless)
        #expect(QQMusicAdapter.qqQuality(for: .hiResolution) == .hires)
        #expect(QQMusicAdapter.qqQuality(for: .ultraClearMaster) == .hires)
    }

    @Test func brTierMappingMatchesObservedPrefixes() {
        #expect(QQMusicAdapter.meloxQuality(forBR: "M500") == .standard)
        #expect(QQMusicAdapter.meloxQuality(forBR: "C400") == .standard)
        #expect(QQMusicAdapter.meloxQuality(forBR: "M800") == .high)
        #expect(QQMusicAdapter.meloxQuality(forBR: "F000") == .lossless)
        #expect(QQMusicAdapter.meloxQuality(forBR: "RS01") == .hiResolution)
        #expect(QQMusicAdapter.meloxQuality(forBR: "A000") == nil)

        #expect(QQMusicAdapter.format(forBR: "M500") == "mp3")
        #expect(QQMusicAdapter.format(forBR: "M800") == "mp3")
        #expect(QQMusicAdapter.format(forBR: "C400") == "m4a")
        #expect(QQMusicAdapter.format(forBR: "F000") == "flac")
        #expect(QQMusicAdapter.format(forBR: "RS01") == "flac")
        #expect(QQMusicAdapter.format(forBR: "A000") == nil)

        #expect(QQMusicAdapter.approximateBitrate(forBR: "M500") == 128_000)
        #expect(QQMusicAdapter.approximateBitrate(forBR: "M800") == 320_000)
        #expect(QQMusicAdapter.approximateBitrate(forBR: "F000") == 1_000_000)
        #expect(QQMusicAdapter.approximateBitrate(forBR: "RS01") == 2_000_000)
    }

    @Test func meloxQualityMapsAudioTiers() {
        #expect(QQMusicAdapter.meloxQuality(QQMusicAudioQuality.standard) == .standard)
        #expect(QQMusicAdapter.meloxQuality(QQMusicAudioQuality.exhigh) == .high)
        #expect(QQMusicAdapter.meloxQuality(QQMusicAudioQuality.higher) == .high)
        #expect(QQMusicAdapter.meloxQuality(QQMusicAudioQuality.lossless) == .lossless)
        #expect(QQMusicAdapter.meloxQuality(QQMusicAudioQuality.hires) == .hiResolution)
        #expect(QQMusicAdapter.meloxQuality(nil) == nil)
    }

    // MARK: - 播放源

    @Test func playbackSourceMapsURLBitrateFormatAndQuality() {
        let result = QQMusicService.SongURLResult(
            url: "https://ws.stream.qqmusic.qq.com/M800.mp3?vkey=fixture",
            br: "M800",
            attemptedBRs: ["RS01", "F000", "M800"]
        )
        let source = QQMusicAdapter.playbackSource(from: result)
        #expect(source?.url.absoluteString.contains("M800.mp3") == true)
        #expect(source?.bitrate == 320_000)
        #expect(source?.format == "mp3")
        #expect(source?.quality == .high)
    }

    @Test func playbackSourcePrefersVerifiedQualityOverBRDerivation() {
        var result = QQMusicService.SongURLResult(
            url: "https://ws.stream.qqmusic.qq.com/F000.flac?vkey=fixture",
            br: "F000",
            attemptedBRs: []
        )
        result.verifiedQuality = .hires
        let source = QQMusicAdapter.playbackSource(from: result)
        #expect(source?.quality == .hiResolution)
    }

    @Test func playbackSourceRejectsInvalidURL() {
        // URL(string:) 对控制字符/空格会做百分号编码，真正返回 nil 的是空串。
        let result = QQMusicService.SongURLResult(
            url: "",
            br: "M500",
            attemptedBRs: []
        )
        #expect(QQMusicAdapter.playbackSource(from: result) == nil)
    }
}
