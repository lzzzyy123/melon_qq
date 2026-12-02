import Foundation

enum PersonalFMMode: String {
    case familiar = "FAMILIAR"
    case explore = "EXPLORE"
}

extension NeteaseAPI {
    func homePage(
        refresh: Bool = false,
        cursor: String? = nil
    ) async throws -> HomePagePayload {
        // QQ 移植：QQ 无对齐网易云 block 协议的首页接口。返回空 block
        // payload，HomeRecommendationFallbackLoader 以 QQ 数据源
        //（推荐歌单/新歌/猜你喜欢电台/相似歌曲）填充各分区。
        _ = refresh
        _ = cursor
        return HomePagePayload(blocks: [], hasMore: false, cursor: nil)
    }

    func topSongs(
        region: HomeMusicRegion,
        limit: Int = 12
    ) async throws -> [Song] {
        // QQ 移植：newsong.GetNewSongInfo 推荐新歌（QQ 不分区）。
        _ = region
        return try await QQMusicService.shared.newSongs()
            .prefix(min(max(limit, 1), 100))
            .map(QQMusicAdapter.song)
    }

    func personalizedNewSongs(
        region: HomeMusicRegion,
        limit: Int = 12
    ) async throws -> [Song] {
        // QQ 移植：与 topSongs 同源（QQ 推荐新歌流）。
        _ = region
        return try await QQMusicService.shared.newSongs()
            .prefix(min(max(limit, 1), 100))
            .map(QQMusicAdapter.song)
    }

    func recommendedPodcastPrograms(
        limit: Int = 12
    ) async throws -> [PodcastProgram] {
        // QQ 移植：QQ 音乐无播客生态，返回空列表（入口已在 Phase 1 裁剪）。
        _ = limit
        return []
    }

    func personalFM(
        mode: PersonalFMMode = .explore,
        limit: Int = 30
    ) async throws -> [Song] {
        // QQ 移植：私人电台对应 QQ 电台 99（猜你喜欢）。
        _ = mode
        return try await QQMusicService.shared.radioSongs(id: 99)
            .prefix(min(max(limit, 1), 50))
            .map(QQMusicAdapter.song)
    }

    private func homeCompatibleWeapi<Response: Decodable>(
        _ path: String,
        data: [String: Any]
    ) async throws -> Response {
        do {
            return try await client.weapi(path, data: data)
        } catch is CancellationError {
            throw CancellationError()
        } catch APIError.emptyResponse {
            return try await client.eapi(
                path,
                data: data,
                authenticated: true
            )
        }
    }

}
