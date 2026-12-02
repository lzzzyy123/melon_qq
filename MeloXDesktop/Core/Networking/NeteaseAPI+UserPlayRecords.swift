import Foundation

extension NeteaseAPI {
    func userPlayRecords(
        userID: Int,
        period: UserPlayRecordPeriod
    ) async throws -> [UserPlayRecord] {
        // QQ 移植：QQ 网页协议无播放排行接口；返回空列表。
        _ = userID
        _ = period
        return []
    }
}
