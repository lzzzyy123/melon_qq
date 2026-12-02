import Foundation

extension NeteaseAPI {
    func songWiki(id: Int) async throws -> SongWiki {
        // QQ 移植：QQ 无歌曲维基；返回空负载（视图按 isEmpty 降级）。
        _ = id
        return SongWiki(noContent: ())
    }
}
