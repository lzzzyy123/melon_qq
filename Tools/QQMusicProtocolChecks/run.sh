#!/bin/bash
# QQ 音乐协议层本地验证。
# 编译 MeloXShared/Networking/QQMusic 的真实源码（与 iOS/Desktop 两个 target
# 共享的同一份，经 symlink），并运行移植自 Coda 的 QQ 测试 + QRC 解码 golden。
#
# 工具链自适应：
# - Xcode.app 已安装（xcode-select 指向 Xcode）→ 原生 `swift test`，
#   swift-testing 随工具链发布，无需任何辅助步骤。
# - 仅 CLT → Testing.swiftmodule 不随 CLT 分发，沿用两段式配方：
#   先无 Testing 编译测试对象，再挂 CLT 的 Testing.framework 模块跑 runner。
#
# 用法：bash Tools/QQMusicProtocolChecks/run.sh
set -euo pipefail
cd "$(dirname "$0")"

mkdir -p .tmp .mc .build/arm64-apple-macosx/debug/Modules 2>/dev/null || true

if xcode-select -p 2>/dev/null | grep -q "Xcode.app"; then
    # Xcode 工具链：原生路径。
    exec env -u MELOX_CLT_TESTING \
        TMPDIR="$PWD/.tmp" CLANG_MODULE_CACHE_PATH="$PWD/.mc" \
        swift test --disable-sandbox
fi

# CLT-only 配方（历史路径，保留给无 Xcode 的机器）。
CLT=/Library/Developer/CommandLineTools/Library/Developer/Frameworks
export MELOX_CLT_TESTING=1
export TMPDIR="$PWD/.build/tmpdir"
export CLANG_MODULE_CACHE_PATH="$PWD/.build/module-cache"
mkdir -p "$TMPDIR" "$CLANG_MODULE_CACHE_PATH"

# 阶段 1：不带 Testing.swiftmodule 符号链接编译测试对象（保留 autolink 记录）。
rm -f .build/arm64-apple-macosx/debug/Modules/Testing.swiftmodule
swift build --build-tests --disable-sandbox \
  -Xswiftc -Xfrontend -Xswiftc -disable-cross-import-overlays

# 阶段 2：暴露 Testing.swiftmodule，删掉派生 runner（否则 canImport(Testing)
# 失败，SPM 会静默跑 0 个测试）。
ln -sfn "$CLT/Testing.framework/Versions/A/Modules/Testing.swiftmodule" \
  .build/arm64-apple-macosx/debug/Modules/
rm -rf .build/arm64-apple-macosx/debug/QQMusicProtocolChecksPackageTests.derived

# 阶段 3：跑测试（runner 重新生成时 Testing 可见）。
exec swift test --disable-sandbox \
  -Xswiftc -Xfrontend -Xswiftc -disable-cross-import-overlays
