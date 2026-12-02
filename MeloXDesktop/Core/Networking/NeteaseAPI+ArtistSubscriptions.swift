import Foundation

extension NeteaseAPI {
    func subscribedArtists(limit: Int = 2_000) async throws -> [Artist] {
        // QQ 移植：QQ 音乐网页协议暂无“已收藏歌手”列表接口；待后续接入。
        _ = limit
        return []
    }

    func setArtistFollowed(id: Int, isFollowed: Bool) async throws {
        // QQ 移植：歌手关注写接口未随协议层移植。
        _ = id
        _ = isFollowed
        throw APIError.invalidResponse
    }
}
