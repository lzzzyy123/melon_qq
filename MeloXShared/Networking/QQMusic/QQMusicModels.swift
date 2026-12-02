// QQ 音乐协议层轻量模型。
// Adapted from Wow-CaiCai/Coda (AGPL-3.0 project; these definitions are
// MIT-lineage per Coda/ThirdPartyNotices/Beans-Music.md,
// QQMusicProtocolReferences.md). Sources adapted: ProviderModels.swift,
// SettingsManager.swift (AudioQuality), AudioQualityCheck.swift,
// MusicMembership.swift (qq subset), NeteaseAPI.swift (SearchType raw values).
// MeloX 移植改造：类型加 nonisolated（工程默认 MainActor 隔离），
// 剥离多平台聚合字段（kugou/qishui/bodian），QQ 专属命名。
import Foundation

// MARK: - 请求错误

nonisolated enum QQRequestError: LocalizedError, Sendable {
    case network
    case httpStatus(Int, String)
    case decoding(String)
    case unknown(String)
    /// 需要登录（替代 Coda 侧跨模块借用的 NeteaseAPIError.needLogin）。
    case needLogin
    /// 歌曲来源信息失效（替代 Coda 侧 MusicProviderError.missingTrack）。
    case missingTrack

    nonisolated var errorDescription: String? {
        switch self {
        case .network: return "网络连接失败，请检查网络"
        case .httpStatus(let code, let snippet):
            return snippet.isEmpty ? "服务器响应异常（\(code)）" : "服务器响应异常（\(code)）\(snippet)"
        case .decoding:
            return "音乐平台响应格式异常，请稍后重试"
        case .unknown(let message): return message
        case .needLogin: return "需要登录"
        case .missingTrack: return "歌曲来源信息已失效，请重新加载歌单或搜索"
        }
    }
}

// MARK: - 音质

/// 请求档位（QQ BR 的客户端目标档）。
nonisolated enum QQMusicQuality: String, CaseIterable, Identifiable, Sendable {
    case standard
    case higher
    case exhigh
    case lossless
    case hires

    nonisolated var id: String { rawValue }

    nonisolated var displayName: String {
        switch self {
        case .standard: return "标准"
        case .higher: return "较高"
        case .exhigh: return "极高"
        case .lossless: return "无损"
        case .hires: return "Hi-Res"
        }
    }

    /// 当前官方播放音质（默认 Hi-Res；不可用时由接口自行降级）。
    nonisolated static var current: QQMusicQuality {
        QQMusicQuality(rawValue: QQMusicQuality.exhigh.rawValue) ?? .hires
    }
}

/// 实测音质档位（vkey/流探测后确认的档位）。
/// case 顺序即档位高低序，`allCases.firstIndex` 用于择优。
nonisolated enum QQMusicAudioQuality: String, CaseIterable, Identifiable, Sendable {
    case standard
    case higher
    case exhigh
    case lossless
    case hires
    case jyeffect
    case sky
    case jymaster

    nonisolated var id: String { rawValue }

    nonisolated var displayName: String {
        switch self {
        case .standard: return "标准"
        case .higher: return "较高"
        case .exhigh: return "极高"
        case .lossless: return "无损"
        case .hires: return "Hi-Res"
        case .jyeffect: return "高清臻音"
        case .sky: return "沉浸环绕声"
        case .jymaster: return "超清母带"
        }
    }
}

/// 流头/探测结果的音质判定（移植 Coda AudioQualityCheck 中协议层用到的部分，
/// 本地文件档位检测依赖 AudioToolbox 的部分不随协议层搬运）。
nonisolated enum QQMusicQualityCheck: Sendable {
    nonisolated static func bitrateBPS(_ value: Double) -> Double? {
        guard value.isFinite, value > 0 else { return nil }
        return value < 1000 ? value * 1000 : value
    }

    nonisolated static func lossyTier(
        bitrate: Double?,
        fallback: QQMusicAudioQuality? = nil
    ) -> QQMusicAudioQuality? {
        if let bitrate {
            if bitrate <= 128_000 { return .standard }
            if bitrate <= 192_000 { return .higher }
            return .exhigh
        }
        if let fallback, [.standard, .higher, .exhigh].contains(fallback) { return fallback }
        return nil
    }

    nonisolated static func isLossless(_ codec: String) -> Bool {
        ["flac", "alac", "wav", "wave", "pcm", "lpcm", "ape"].contains(codec.lowercased())
    }

    nonisolated static func isLossy(_ codec: String) -> Bool {
        ["aac", "mp4a", "he-aac", "mp3", "mpeg", "opus", "vorbis", "ogg"].contains(codec.lowercased())
    }

    nonisolated static func losslessTier(
        sampleRate: Double,
        bitDepth: Int
    ) -> QQMusicAudioQuality {
        sampleRate > 48_000 || bitDepth > 16 ? .hires : .lossless
    }

    nonisolated static func flacTier(header: Data) -> QQMusicAudioQuality? {
        let bytes = Array(header.prefix(42))
        guard bytes.count == 42, bytes.prefix(4).elementsEqual("fLaC".utf8),
              bytes[4] & 0x7f == 0, bytes[5] == 0, bytes[6] == 0, bytes[7] == 34 else { return nil }
        let info = bytes[18..<26].reduce(UInt64(0)) { ($0 << 8) | UInt64($1) }
        let sampleRate = info >> 44
        let bitDepth = ((info >> 36) & 31) + 1
        guard sampleRate > 0 else { return nil }
        return losslessTier(sampleRate: Double(sampleRate), bitDepth: Int(bitDepth))
    }

    nonisolated static func remoteTier(
        url address: String,
        session: URLSession,
        bitrate: Double? = nil
    ) async -> QQMusicAudioQuality? {
        guard let url = URL(string: address), ["http", "https"].contains(url.scheme?.lowercased() ?? ""),
              url.host != nil else { return nil }
        var request = URLRequest(url: url, timeoutInterval: 5)
        request.setValue("bytes=0-41", forHTTPHeaderField: "Range")
        guard let (bytes, response) = try? await session.bytes(for: request),
              let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else { return nil }
        var header = Data()
        do {
            for try await byte in bytes {
                header.append(byte)
                if header.count == 42 { break }
            }
        } catch { return nil }
        return tier(header: header, mimeType: http.mimeType, bitrate: bitrate)
    }

    /// 从流的前若干字节（FLAC 至少 42 字节）判定档位。
    nonisolated static func tier(
        header: Data,
        mimeType: String?,
        bitrate: Double? = nil
    ) -> QQMusicAudioQuality? {
        if let tier = flacTier(header: header) { return tier }
        let type = mimeType?.lowercased()
        let mp3 = type == "audio/mpeg" && header.starts(with: "ID3".utf8)
        let adts = type == "audio/aac" && header.count >= 2 && header[0] == 0xff && header[1] & 0xf6 == 0xf0
        return mp3 || adts ? (lossyTier(bitrate: bitrate) ?? .standard) : nil
    }

    /// 字节数+时长估算码率（kbps）。
    nonisolated static func estimatedBitrate(
        byteCount: Double,
        durationSeconds: Double
    ) -> Double {
        guard durationSeconds > 0, byteCount > 0 else { return 0 }
        return byteCount * 8 / durationSeconds / 1000
    }
}

// MARK: - 目录搜索类型

/// QQ 侧目录搜索类型（对齐原网易云搜索类型 raw 值语义，
/// songs→QQ search_type 0 / artists→1 / albums→2，playlists 走歌单通道）。
nonisolated enum QQCatalogSearchType: Int, Sendable {
    case songs = 1
    case albums = 10
    case artists = 100
    case playlists = 1_000
}

// MARK: - 曲目 / 歌单 / 歌手 / 专辑

nonisolated struct QQSong: Identifiable, Hashable, Codable, Sendable {
    /// QQ songid（数字主键）。
    let id: Int
    let name: String
    /// 艺术名列表，以 " / " 连接。
    let artists: String
    let album: String
    let coverURL: URL?
    let duration: TimeInterval
    /// QQ 音乐 songmid（获取播放地址与歌词的主键）。
    let qqMid: String?
    /// QQ 音乐音频文件 media_mid；部分歌曲与 songmid 不同，取 vkey 时必须优先使用。
    let qqMediaMid: String?
    let qqAlbumMID: String?
    let qqArtistReferences: [QQArtist]?
    /// 付费/VIP 标记（QQ：0 免费、非 0 付费）。
    let fee: Int

    /// 跨平台唯一标识（避免网易云与 QQ 音乐歌曲 id 撞车）。
    nonisolated var identityKey: String {
        "qq-\(qqMid ?? String(id))"
    }

    nonisolated init(
        id: Int,
        name: String,
        artists: String,
        album: String,
        coverURL: URL?,
        duration: TimeInterval,
        qqMid: String? = nil,
        qqMediaMid: String? = nil,
        qqAlbumMID: String? = nil,
        qqArtistReferences: [QQArtist]? = nil,
        fee: Int = 0
    ) {
        self.id = id
        self.name = name
        self.artists = artists
        self.album = album
        self.coverURL = coverURL
        self.duration = duration
        self.qqMid = qqMid
        self.qqMediaMid = qqMediaMid
        self.qqAlbumMID = qqAlbumMID
        self.qqArtistReferences = qqArtistReferences
        self.fee = fee
    }
}

nonisolated struct QQArtist: Identifiable, Hashable, Codable, Sendable {
    /// singerMID；无 mid 时由调用方合成稳定占位（如 "qq-name-<名>"）。
    let id: String
    let name: String
    let coverURL: URL?

    nonisolated init(id: String, name: String, coverURL: URL?) {
        self.id = id
        self.name = name
        self.coverURL = coverURL
    }
}

nonisolated struct QQAlbum: Identifiable, Hashable, Codable, Sendable {
    /// albummid。
    let id: String
    let name: String
    let artistName: String
    let coverURL: URL?
    var trackCount: Int? = nil
    var releaseType: String? = nil

    nonisolated init(
        id: String,
        name: String,
        artistName: String,
        coverURL: URL?,
        trackCount: Int? = nil,
        releaseType: String? = nil
    ) {
        self.id = id
        self.name = name
        self.artistName = artistName
        self.coverURL = coverURL
        self.trackCount = trackCount
        self.releaseType = releaseType
    }
}

nonisolated struct QQPlaylist: Identifiable, Hashable, Codable, Sendable {
    /// dissid / diss_id / tid；“我喜欢”使用稳定占位 -201。
    let id: Int
    var name: String
    var coverURL: URL?
    let trackCount: Int
    /// 自建歌单 dirid（写操作必需）。
    var qqDirectoryID: Int? = nil
    var isQQRadio: Bool? = nil
    var ownerID: String? = nil
    var isOwned: Bool? = nil
    var isSubscribed: Bool? = nil

    nonisolated init(
        id: Int,
        name: String,
        coverURL: URL?,
        trackCount: Int = 0
    ) {
        self.id = id
        self.name = name
        self.coverURL = coverURL
        self.trackCount = trackCount
    }
}

nonisolated struct QQSongComment: Identifiable, Hashable, Sendable {
    let id: Int
    let content: String
    let nickname: String
    let avatarURL: URL?
    let time: Date
    let likedCount: Int
    let isHot: Bool

    nonisolated init(
        id: Int,
        content: String,
        nickname: String,
        avatarURL: URL?,
        time: Date,
        likedCount: Int,
        isHot: Bool = false
    ) {
        self.id = id
        self.content = content
        self.nickname = nickname
        self.avatarURL = avatarURL
        self.time = time
        self.likedCount = likedCount
        self.isHot = isHot
    }

    nonisolated init?(json: [String: Any], isHot: Bool = false) {
        guard let id = json["commentId"] as? Int else { return nil }
        self.id = id
        content = json["content"] as? String ?? ""
        let user = json["user"] as? [String: Any]
        nickname = user?["nickname"] as? String ?? ""
        let avatar = user?["avatarUrl"] as? String ?? ""
        avatarURL = avatar.isEmpty ? nil : URL(string: avatar)
        let ms = json["time"] as? Int ?? 0
        time = Date(timeIntervalSince1970: Double(ms) / 1000.0)
        likedCount = json["likedCount"] as? Int ?? 0
        self.isHot = isHot
    }
}

// MARK: - 榜单 / 分类 / 推荐模式

/// QQ 峰尖榜总览项。
nonisolated struct QQTopInfo: Identifiable, Hashable, Sendable {
    let id: Int
    let name: String
    let subTitle: String
    let topSongNames: [String]
    let coverURL: URL?
}

nonisolated struct QQMusicCatalogOption: Identifiable, Hashable, Sendable {
    let id: Int
    let name: String
}

nonisolated struct QQMusicRecommendationMode: Identifiable, Hashable, Sendable {
    let id: String
    let name: String
    let poolID: String?

    /// QQ 自己的“猜你喜欢”电台，未选场景池时播放。
    nonisolated static let guessYouLike = Self(
        id: "guess-you-like",
        name: "猜你喜欢",
        poolID: nil
    )
}

// MARK: - 账号状态

nonisolated enum QQMusicAccountValidity: String, Sendable {
    case checking = "验证中…"
    case valid = "有效"
    case invalid = "失效"
    case unknown = "暂无法验证"
}

/// QQ 会员状态（移植 Coda MusicMembership 的 QQ 子集与解析器）。
nonisolated enum QQMusicMembership: String, Codable, Sendable {
    case unknown = "会员状态未知"
    case none = "非会员"
    case qqGreen = "绿钻"
    case qqDeluxe = "豪华绿钻"
    case qqSuper = "超级会员"

    nonisolated var isMember: Bool { self != .unknown && self != .none }

    nonisolated static func qq(_ response: [String: Any], now: Date = Date()) -> Self {
        guard integer(response["code"]) == 0,
              let rpc = response["req_0"] as? [String: Any], integer(rpc["code"]) == 0,
              let data = rpc["data"] as? [String: Any], let identity = data["identity"] as? [String: Any] else { return .unknown }
        func active(_ flag: String, end: String) -> Bool {
            guard (integer(identity[flag]) ?? 0) > 0 else { return false }
            return expiry(identity[end]).map { $0 > now } ?? true
        }
        // `svip` 在该 RPC 中是绿钻身份；HugeVip 标记 QQ 音乐的超级订阅。
        if active("HugeVip", end: "HugeVipEnd") { return .qqSuper }
        if active("LMFlag", end: "LMEnd") || active("svip", end: "overdate") { return .qqDeluxe }
        if active("vip", end: "overdate") { return .qqGreen }
        let flags = ["HugeVip", "LMFlag", "svip", "vip"].compactMap { integer(identity[$0]) }
        return flags.isEmpty ? .unknown : .none
    }

    nonisolated private static func integer(_ value: Any?) -> Int? {
        if let number = value as? NSNumber { return number.intValue }
        if let text = value as? String { return Int(text) }
        return nil
    }

    nonisolated private static func expiry(_ value: Any?) -> Date? {
        if let number = value as? NSNumber { return timestamp(number.doubleValue) }
        guard let text = value as? String else { return nil }
        if text.count != 8, let number = Double(text) { return timestamp(number) }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "Asia/Shanghai")
        for format in ["yyyy-MM-dd HH:mm:ss", "yyyy-MM-dd", "yyyyMMdd"] {
            formatter.dateFormat = format
            if let date = formatter.date(from: text) { return date }
        }
        return nil
    }

    nonisolated private static func timestamp(_ value: Double) -> Date? {
        // 秒级时间戳小于毫秒级 10 倍以上；两者都换算到 Date（对齐 Coda 原逻辑）。
        Date(timeIntervalSince1970: value > 100_000_000_000 ? value / 1000 : value)
    }
}

// MARK: - 登录状态通知

nonisolated extension Notification.Name {
    static let qqLoginDidUpdate = Notification.Name("melox.qqLoginDidUpdate")
}
