import Foundation

extension NeteaseAPI {
    func subscribedAlbums(limit: Int = 2_000) async throws -> [Album] {
        // QQ 移植：QQ 音乐网页协议暂无“已收藏专辑”列表接口；歌手/专辑
        // 订阅状态可单查（albumSubscribed(mid:)），列表聚合待后续接入。
        return []
    }}

private struct SubscribedAlbumsResponse: Decodable {
    let code: Int
    let albums: [Album]?
    let message: String?

    enum CodingKeys: String, CodingKey {
        case code
        case albums = "data"
        case message
    }
}
