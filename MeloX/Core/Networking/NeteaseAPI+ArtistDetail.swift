import Foundation

extension NeteaseAPI {
    func artistIntroduction(id: Int) async throws -> ArtistIntroduction {
        // QQ 移植：歌手简介来自 GetSingerDetail wiki 描述。
        guard let qqArtist = qqArtistsByStableID[id] else {
            return ArtistIntroduction(briefDesc: nil, introduction: [])
        }
        let profile = try await QQMusicService.shared.singerProfile(
            mid: qqArtist.id,
            name: qqArtist.name
        )
        return ArtistIntroduction(briefDesc: profile.description, introduction: [])
    }

    func artistHeadInfo(id: Int) async throws -> ArtistHeadInfo? {
        // QQ 移植：歌手头部信息（封面/简介）来自 GetSingerDetail；
        // 曲目数/专辑数由详情页列表自身长度体现。
        guard let qqArtist = qqArtistsByStableID[id] else { return nil }
        let profile = try await QQMusicService.shared.singerProfile(
            mid: qqArtist.id,
            name: qqArtist.name
        )
        return ArtistHeadInfo(
            id: id,
            name: profile.name,
            coverURLString: profile.cover?.absoluteString,
            avatarURLString: profile.cover?.absoluteString,
            briefDesc: profile.description,
            musicSize: nil,
            albumSize: nil,
            mvSize: nil,
            aliases: [],
            identifyDescription: nil
        )
    }
}
