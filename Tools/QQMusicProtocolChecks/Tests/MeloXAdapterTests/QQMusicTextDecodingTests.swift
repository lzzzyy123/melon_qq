import Foundation
import Testing
@testable import MeloXIOSModelChecks

/// QQ 音乐文本字段 HTML 实体反转义。
/// 回归场景：歌单详情接口（fcg_ucc_getcdinfo）的 `dissname` 返回
/// `&#127947;&#65039;`，歌单列表接口返回明文 🏋️ —— 适配层归一后应显示一致。
@Suite("QQ 文本实体反转义")
struct QQMusicTextTests {

    // MARK: - 数字实体

    @Test("十进制实体：🏋️ Emoji")
    func decimalEntities() {
        #expect(QQMusicText.decoded("&#127947;&#65039;") == "🏋️")
        #expect(QQMusicText.decoded("&#20013;&#25991;") == "中文")
    }

    @Test("十六进制实体（小写/大写 x）")
    func hexEntities() {
        #expect(QQMusicText.decoded("&#x1F3CB;&#xFE0F;") == "🏋️")
        #expect(QQMusicText.decoded("&#X1F3CB;") == "🏋")
    }

    @Test("数字与命名实体混合")
    func mixedEntities() {
        #expect(QQMusicText.decoded("&#x1F3CB; &amp; &#127947;") == "🏋 & 🏋")
    }

    // MARK: - 命名实体

    @Test("常见命名实体")
    func namedEntities() {
        #expect(QQMusicText.decoded("&amp;") == "&")
        #expect(QQMusicText.decoded("&quot;") == "\"")
        #expect(QQMusicText.decoded("&apos;") == "'")
        #expect(QQMusicText.decoded("&lt;") == "<")
        #expect(QQMusicText.decoded("&gt;") == ">")
        #expect(QQMusicText.decoded("&nbsp;") == "\u{00A0}")
    }

    @Test("实体在句中")
    func entitiesInsideSentences() {
        #expect(QQMusicText.decoded("K&amp;D&apos;s Playlist") == "K&D's Playlist")
        #expect(QQMusicText.decoded("A &amp; B &amp; C") == "A & B & C")
    }

    // MARK: - 边界：不误伤普通文本

    @Test("无实体的文本原样返回")
    func plainTextUntouched() {
        #expect(QQMusicText.decoded("晴天 (Live)") == "晴天 (Live)")
        #expect(QQMusicText.decoded("R&B / Soul") == "R&B / Soul")
    }

    @Test("孤立 & 与无分号序列保留")
    func danglingAmpersandPreserved() {
        #expect(QQMusicText.decoded("Tom & Jerry") == "Tom & Jerry")
        #expect(QQMusicText.decoded("AT&T; 后面没有实体") == "AT&T; 后面没有实体")
    }

    @Test("未知命名实体按原文保留")
    func unknownEntityPreserved() {
        #expect(QQMusicText.decoded("&unknownentity;") == "&unknownentity;")
        #expect(QQMusicText.decoded("&#xZZTOP;") == "&#xZZTOP;")
    }

    @Test("超长伪实体不被吞噬")
    func overlongPseudoEntityPreserved() {
        let raw = "&abcdefghijklmnopqrstuvwxyz;"
        #expect(QQMusicText.decoded(raw) == raw)
    }

    @Test("可选版本：nil 与空串透传")
    func optionalPassThrough() {
        #expect(QQMusicText.decoded(nil as String?) == nil)
        #expect(QQMusicText.decoded("") == "")
    }

    @Test("控制字符数字实体按原文保留")
    func controlCodeEntityPreserved() {
        #expect(QQMusicText.decoded("&#0;") == "&#0;")
    }
}

/// 适配器层面的回归：实体编码的 QQ 模型 → 展示模型应输出明文。
@Suite("QQ 适配器实体归一")
struct QQMusicAdapterTextDecodingTests {

    @Test("歌单详情实体标题（回归：🏋️）")
    func playlistDetailTitleDecoded() {
        let qq = QQPlaylist(
            id: 7_612_750_173,
            name: "&#127947;&#65039; 健身歌单",
            coverURL: nil,
            trackCount: 30
        )
        let playlist = QQMusicAdapter.playlist(qq)
        #expect(playlist.name == "🏋️ 健身歌单")
    }

    @Test("歌曲/专辑/歌手名实体解码")
    func songAlbumArtistNamesDecoded() {
        let qq = QQSong(
            id: 1,
            name: "Love &amp; Peace",
            artists: "歌手A &amp; 歌手B",
            album: "&#x4E07;&#x4E07;&#x6CA1;&#x60F3;&#x5230;",
            coverURL: nil,
            duration: 200,
            qqMid: "mid",
            qqMediaMid: nil
        )
        let song = QQMusicAdapter.song(qq)
        #expect(song.name == "Love & Peace")
        #expect(song.album?.name == "万万没想到")
        // 拆分发生在 " / " 上，实体解码不会把 &amp; 变成新的分隔符。
        let artistNames = song.artists.map(\.name)
        #expect(artistNames == ["歌手A & 歌手B"])

        let album = QQMusicAdapter.album(
            QQAlbum(id: "alb", name: "&quot;引号&quot;专辑", artistName: "某&amp;某", coverURL: nil, trackCount: 10, releaseType: nil)
        )
        #expect(album.name == "\"引号\"专辑")
        #expect(album.artists.first?.name == "某&某")
    }

    @Test("明文与编码来源的 Artist 稳定 id 一致")
    func stableIDConsistentAcrossEncodings() {
        let plain = QQSong(
            id: 1, name: "n", artists: "周杰伦", album: "a",
            coverURL: nil, duration: 1, qqMid: nil, qqMediaMid: nil
        )
        let encoded = QQSong(
            id: 2, name: "n", artists: "&#21608;&#26480;&#20262;", album: "a",
            coverURL: nil, duration: 1, qqMid: nil, qqMediaMid: nil
        )
        #expect(QQMusicAdapter.song(plain).artists.first?.id
                == QQMusicAdapter.song(encoded).artists.first?.id)
        #expect(QQMusicAdapter.song(plain).artists.first?.name == "周杰伦")
    }
}
