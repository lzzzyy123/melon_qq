// swift-tools-version: 6.2
// QQ 音乐协议层本地验证 harness（CLT-only 机器，无 Xcode）。
//
// 通过 symlink 编译 MeloX/MeloXShared/Networking/QQMusic 下的真实协议源码
// （MeloX iOS / Desktop 两个 target 共享的那份），并用与工程一致的设置：
// Swift 5 语言模式 + 默认 MainActor 隔离 + MemberImportVisibility。
// 语法/类型验证之外，测试覆盖移植自 Coda 的三套 QQ 测试与 QRC 解码 golden。
//
// CLT 机器跑 swift test 的两步法（Testing.framework 不在默认搜索路径）：
//   1. TMPDIR=$PWD/.build/tmpdir CLANG_MODULE_CACHE_PATH=$PWD/.build/module-cache \
//      MELOX_CLT_TESTING=1 swift build --build-tests --disable-sandbox \
//      -Xswiftc -Xfrontend -Xswiftc -disable-cross-import-overlays
//   2. ln -sfn "$CLT/Frameworks/Testing.framework/Versions/A/Modules/Testing.swiftmodule" \
//      .build/arm64-apple-macosx/debug/Modules/ ；删除同目录 CodaPackageTests 派生目录
//   3. 同环境变量再 swift test --disable-sandbox
import Foundation
import PackageDescription

let cltDeveloperDir = "/Library/Developer/CommandLineTools/Library/Developer"
let cltHasTesting = ProcessInfo.processInfo.environment["MELOX_CLT_TESTING"] == "1"
let cltTestingSwiftSettings: [SwiftSetting] = cltHasTesting
    ? [.unsafeFlags(["-F", cltDeveloperDir + "/Frameworks"])]
    : []
let cltTestingLinkerSettings: [LinkerSetting] = cltHasTesting
    ? [.unsafeFlags([
        "-F", cltDeveloperDir + "/Frameworks",
        "-Xlinker", "-rpath", "-Xlinker", cltDeveloperDir + "/Frameworks",
        "-Xlinker", "-rpath", "-Xlinker", cltDeveloperDir + "/usr/lib",
    ])]
    : []

let appMirrorSettings: [SwiftSetting] = [
    .swiftLanguageMode(.v5),
    .defaultIsolation(MainActor.self),
    .enableUpcomingFeature("MemberImportVisibility"),
]

let package = Package(
    name: "QQMusicProtocolChecks",
    platforms: [.macOS("15.0"), .iOS("16.0")],
    targets: [
        .target(
            name: "QQMusicProtocol",
            path: "Sources/QQMusicProtocol",
            swiftSettings: appMirrorSettings
        ),
        .testTarget(
            name: "QQMusicProtocolTests",
            dependencies: ["QQMusicProtocol"],
            path: "Tests/QQMusicProtocolTests",
            swiftSettings: appMirrorSettings + cltTestingSwiftSettings,
            linkerSettings: cltTestingLinkerSettings
        ),
    ]
)
