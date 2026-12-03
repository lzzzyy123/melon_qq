import Foundation

/// QQ 音乐文本字段统一反转义。
///
/// QQ 的部分接口会把标题/名字等文本以 HTML 实体编码返回（典型：歌单详情
/// fcg_ucc_getcdinfo 的 `dissname` 返回 `&#127947;&#65039;`），而同类字段在
/// 另一些接口（歌单列表 GetUserPlaylist 的 `dirName`）又返回明文。展示模型
/// 统一经 `decoded(_:)` 归一，两种来源显示一致。
///
/// 支持：
/// - 十进制数字实体 `&#127947;`；
/// - 十六进制数字实体 `&#x1F3CB;` / `&#X1F3CB;`；
/// - 常见命名实体 `&amp;` `&quot;` `&apos;` `&lt;` `&gt;` `&nbsp;`。
///
/// 其余 `&…;` 序列按原样保留（避免误伤以 `&` 开头的正常文本）。
nonisolated enum QQMusicText {
    /// 常见命名实体（QQ 网页端实际出现的集合）。
    private static let namedEntities: [String: String] = [
        "amp": "&",
        "quot": "\"",
        "apos": "'",
        "lt": "<",
        "gt": ">",
        "nbsp": "\u{00A0}",
    ]

    /// 实体体部长度上限（`#x1F3CB`、`nbsp` 等），超长按普通文本处理，
    /// 防止无分号长串被误当实体吞噬。
    private static let maxEntityBodyLength = 10

    static func decoded(_ raw: String?) -> String? {
        guard let raw, !raw.isEmpty else { return raw }
        return decoded(raw)
    }

    static func decoded(_ raw: String) -> String {
        guard raw.contains("&") else { return raw }
        var output = String()
        output.reserveCapacity(raw.utf16.count)
        var rest = Substring(raw[...])
        while let amp = rest.firstIndex(of: "&") {
            output.append(contentsOf: rest[..<amp])
            rest = rest[rest.index(after: amp)...]
            guard let semicolon = rest.firstIndex(of: ";"),
                  rest.distance(from: rest.startIndex, to: semicolon)
                      <= maxEntityBodyLength,
                  semicolon != rest.startIndex else {
                output.append("&")
                continue
            }
            let body = rest[..<semicolon]
            rest = rest[rest.index(after: semicolon)...]
            if let decoded = decodeEntity(body) {
                output.append(decoded)
            } else {
                output.append("&")
                output.append(contentsOf: body)
                output.append(";")
            }
        }
        output.append(contentsOf: rest)
        return output
    }

    /// 实体体部 → 明文；无法识别返回 nil（调用方按原文保留）。
    private static func decodeEntity(_ body: Substring) -> String? {
        if body.hasPrefix("#") {
            let digits = body.dropFirst()
            let scalar: Unicode.Scalar?
            if digits.hasPrefix("x") || digits.hasPrefix("X") {
                scalar = UInt32(digits.dropFirst(), radix: 16)
                    .flatMap(Unicode.Scalar.init)
            } else {
                scalar = UInt32(digits).flatMap(Unicode.Scalar.init)
            }
            // 控制字符区（含 NUL）不是可展示文本，按原文保留。
            guard let scalar, scalar.value != 0, !(0x1...0x1F).contains(scalar.value) else { return nil }
            return String(Character(scalar))
        }
        return namedEntities[String(body)]
    }
}
