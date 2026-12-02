import Foundation

extension NeteaseAPI {
    func removeSong(id: Int, fromPlaylistID playlistID: Int) async throws {
        try await manipulatePlaylistTrack(id: id, playlistID: playlistID, operation: "del")
    }

    func manipulatePlaylistTrack(id: Int, playlistID: Int, operation: String) async throws {
        // QQ 移植：AddSonglist / DelSonglist（dirid 由协议层按 tid 解析）。
        try await QQMusicService.shared.updatePlaylistTracks(
            tid: playlistID,
            songIDs: [id],
            adding: operation == "add"
        )
    }

    func deletePlaylist(id: Int) async throws {
        // QQ 移植：DeleteUserPlaylists。
        try await QQMusicService.shared.deletePlaylist(tid: id)
    }

    func createPlaylist(name: String, isPrivate: Bool) async throws -> Playlist {
        // QQ 移植：CreatePlaylist（隐私歌单 QQ 无对应概念，统一公开）。
        let created = try await QQMusicService.shared.createPlaylist(
            name: name,
            isPrivate: isPrivate
        )
        return QQMusicAdapter.playlist(created)
    }
}
