#!/bin/bash
# QQ 音乐协议层本地验证（CLT-only 机器；无 Xcode.app 时 xcodebuild 不可用）。
# 编译 MeloXShared/Networking/QQMusic 的真实源码（与 iOS/Desktop 两个 target
# 共享的同一份，经 symlink），并运行移植自 Coda 的 QQ 测试 + QRC 解码 golden。
#
# 用法：bash Tools/QQMusicProtocolChecks/run.sh
set -euo pipefail
cd "$(dirname "$0")"

CLT=/Library/Developer/CommandLineTools/Library/Developer/Frameworks
export MELOX_CLT_TESTING=1
export TMPDIR="$PWD/.build/tmpdir"
export CLANG_MODULE_CACHE_PATH="$PWD/.build/module-cache"
mkdir -p "$TMPDIR" "$CLANG_MODULE_CACHE_PATH" .build/arm64-apple-macosx/debug/Modules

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
