import Foundation

extension NeteaseAPI {
    func searchSuggestions(_ keywords: String) async throws -> [String] {
        // QQ 移植：smartbox 联想词（type=0 歌曲联想）。
        try await QQMusicService.shared.searchSuggestions(keyword: keywords)
    }
}
