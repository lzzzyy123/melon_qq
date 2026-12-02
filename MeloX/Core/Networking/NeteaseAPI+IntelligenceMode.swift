import Foundation

extension NeteaseAPI {
    func intelligenceModeSongs(
        seedSongID: Int,
        playlistID: Int
    ) async throws -> [Song] {
        // QQ 移植：心动模式以相似歌曲承接（TrackRelationServer）。
        _ = playlistID
        return try await QQMusicService.shared.similarSongs(
            songID: seedSongID,
            limit: 50
        )
        .map(QQMusicAdapter.song)
    }
}

private enum IntelligenceModeError: LocalizedError {
    case emptyRecommendations

    var errorDescription: String? {
        L10n.string("ui.error.heart_mode.no_playable_song")
    }
}
