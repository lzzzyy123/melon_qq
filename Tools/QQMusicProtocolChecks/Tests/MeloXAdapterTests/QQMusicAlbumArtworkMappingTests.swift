import Foundation
import Testing
@testable import MeloXIOSModelChecks

/// 封面链路：QQSong.coverURL 必须一路进 Album.picURL——播放页大图、
/// 歌单曲目行缩略图与背景取色全部依赖它（回归：曾被适配器丢弃）。
@Suite("QQ 封面映射")
struct QQMusicAlbumArtworkMappingTests {

    @Test("曲目封面传入轻量 Album")
    func songCoverURLFlowsIntoAlbum() {
        let qq = QQSong(
            id: 1,
            name: "晴天",
            artists: "周杰伦",
            album: "叶惠美",
            coverURL: URL(string: "https://y.gtimg.cn/music/photo_new/T002R300x300M000000MkMni19ClKG_5.jpg"),
            duration: 269,
            qqMid: "0039MnYb0qxYhV",
            qqMediaMid: nil
        )
        let song = QQMusicAdapter.song(qq)
        let album = song.album
        #expect(album != nil)
        #expect(album?.picURL == "https://y.gtimg.cn/music/photo_new/T002R300x300M000000MkMni19ClKG_5.jpg")
        #expect(album?.artworkURL?.absoluteString.hasPrefix("https://y.gtimg.cn/") == true)
    }

    @Test("无封面时 Album.picURL 为 nil 而非崩溃")
    func songWithoutCoverYieldsNil() {
        let qq = QQSong(
            id: 2,
            name: "没有封面的歌",
            artists: "歌手",
            album: "专辑",
            coverURL: nil,
            duration: 200,
            qqMid: nil,
            qqMediaMid: nil
        )
        #expect(QQMusicAdapter.song(qq).album?.picURL == nil)
        #expect(QQMusicAdapter.song(qq).album?.artworkURL == nil)
    }

    @Test("albumName 显式封面参数")
    func albumNameAcceptsCover() {
        let url = URL(string: "https://y.gtimg.cn/music/photo_new/T002R300x300M000002NqA1X.jpg")
        let withCover = QQMusicAdapter.albumName("范特西", mid: "002NqA1X", coverURL: url)
        #expect(withCover?.picURL == url?.absoluteString)
        let withoutCover = QQMusicAdapter.albumName("范特西", mid: "002NqA1X", coverURL: nil)
        #expect(withoutCover?.picURL == nil)
        #expect(withoutCover?.qqMid == "002NqA1X")
    }
}
