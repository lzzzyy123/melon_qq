import Foundation
import Testing
@testable import QQMusicProtocol

/// QRC 歌词解码链路 golden 测试（hex → 3 密钥改 DES → zlib → QRC XML → 实体解码）。
///
/// 全部夹具为静态常量，由真实解码器验证生成：对样本做 zlib 压缩 +
/// 0 填充 8 字节对齐 + 与 decrypt 相逆的 3 密钥级联加密
/// （decrypt 为 D_k0(E_k1(D_k2(·)))，其逆为 E_k0(D_k1(E_k2(·)))），
/// 经真实 `QQMusicLyricDecoder.decode` 往返确认后固化。锁定当前实现行为，
/// 防止移植/重构时 S 盒、密钥顺序、置换表、字节序、zlib 包装被误改。
struct QRCDecodeGoldenTests {
    /// LyricType="1"（逐字 QRC）：多行内容、逐字时间标签、&quot; 实体。
    static let goldenHex =
        "a6440f79051b3b6617010cff0c04aafc3ed1d31b50ff0106174298a75e73e87d"
        + "d93dc06c8ffc166cdbb2eeea36af4bbce662e288e82d290bd8afaf90bc052d27e"
        + "89d0de46a37adde4575649b4942fe38dbde3318b0f168d4e40d9016f2bddeedf"
        + "87e0f1fe1ac6928ab9ea0d82541c37c2925ad37fbc3d0903c4651347c2838bc8"
        + "b4c08e3e2ebedd6e7d73040a07e327c7149d5af30684c1513bdaafa95b9bf894"
        + "d03c538d41223613dbe3be54397dda1c9caeee8ef0a6af77095cc5afc8951971"
        + "4296dc36b0b5b48b925e7083b39c6b8e7ad39d133a96d670893c37e7d4ccd7c4"
        + "ba0e0a3d9ce5404e12ce1b8a0f40e74ec0c4397b82ce0b511aa25c67365d06af"
        + "2d41f28addf976c94f145d8d83a6d145f07ac827123b783"

    static let expectedLyric = "[offset:0]\n"
        + "(0,2500)金(2500,1200)色(3700,800)港(4500,900)湾(5400,3000) \"Golden\"\n"
        + "(8400,2000)夜(10400,3000)与(13400,2600)灯(16000,999999)"

    /// LyricType="0"（行级）：解码器按 1→0 顺序回退提取。
    static let lineLevelHex =
        "0c8d67dd3e549974b64ed2680459f13881aa15d10db4cc8324b86311d0d741bd"
        + "6af5d8724f2b7571b2b2bf976be395e454a23ccb367e464b21d3e3d96109c4a"
        + "83e6466f98a1f73e11da3f843bff47595cd4211122f0c210cfba67216f74356"
        + "befd5e5712df6ec9230a9989f9a3ab533b"

    /// 没有 Lyric_1 标签的 XML，且整体不以 "[" 开头：返回 nil。
    static let noLyricTagHex =
        "0c8d67dd3e549974b64ed2680459f13881aa15d10db4cc8324b86311d0d741bd"
        + "6af5d8724f2b7571b2b2bf976be395e454a23ccb367e464b21d3e3d96109c4a"
        + "84b8b5ebad11bdcce16ce8c0b6e819a92"

    /// 解压后整体就是 "[" 开头的 LRC 文本：原文返回。
    static let rawLRCHex =
        "d0cfca12ce3ba39e24c784743fb10b4e8cd983222a74cddda817cbc96050e239"
        + "9de20842da31ea987eb177ecdb5da48a9353cc19c1b11e6c"

    /// LyricContent 内的五种 XML 实体应还原为原文。
    static let entitiesHex =
        "0c8d67dd3e549974b64ed2680459f13881aa15d10db4cc8324b86311d0d741bd"
        + "6af5d8724f2b7571b2b2bf976be395e454a23ccb367e464b21d3e3d96109c4a"
        + "83e6466f98a1f73e1b6b981815534bddc85e0a728b0038b21e0066a085528f3"
        + "efa59d94e121cba041f1d8c25aa30177687be067423684224b05133b86b4c5c"
        + "1417e4f1a5397a13996c37385dd6023f381"

    // MARK: 主链路

    @Test func goldenFixtureDecodesThroughTheWholeChain() throws {
        let decoded = try #require(QQMusicLyricDecoder.decode(Self.goldenHex))
        #expect(decoded == Self.expectedLyric)
    }

    @Test func lineLevelLyricUsesTheTypeFallback() throws {
        let decoded = try #require(QQMusicLyricDecoder.decode(Self.lineLevelHex))
        #expect(decoded == "line")
    }

    @Test func plainLRCPayloadIsReturnedAsIs() throws {
        let decoded = try #require(QQMusicLyricDecoder.decode(Self.rawLRCHex))
        #expect(decoded == "[ti:gold]\n[00:01.00]first line\n[00:05.00]second line")
    }

    @Test func entitiesDecodeAfterExtraction() throws {
        let decoded = try #require(QQMusicLyricDecoder.decode(Self.entitiesHex))
        #expect(decoded == "a & b \"c\" <d> 'e'")
    }

    @Test func xmlWithoutLyricTagAndNotStartingWithBracketIsRejected() {
        #expect(QQMusicLyricDecoder.decode(Self.noLyricTagHex) == nil)
    }

    // MARK: 输入规约（拒绝而不是崩溃/乱码）

    @Test func oddLengthHexIsRejected() {
        #expect(QQMusicLyricDecoder.decode("abc") == nil)
    }

    @Test func nonHexCharactersAreRejected() {
        #expect(QQMusicLyricDecoder.decode("zzzzzzzzzzzzzzzz") == nil)
    }

    @Test func emptyInputIsRejected() {
        #expect(QQMusicLyricDecoder.decode("") == nil)
    }

    @Test func unalignedCiphertextIsRejected() {
        // 6 字节，不是 8 的倍数：DES 分组前置检查应直接拒绝。
        #expect(QQMusicLyricDecoder.decode("a1b2c3d4e5f6") == nil)
    }

    @Test func alignedGarbageFailsAtZlibOrXMLStageAndReturnsNil() {
        // 16 字节对齐的随机密文：解密得乱码，zlib 或提取阶段必然失败。
        #expect(QQMusicLyricDecoder.decode("00112233445566778899aabbccddeeff") == nil)
    }
}
