#!/usr/bin/env bash
# macOS CI 构建：用普通 application 产品类型 + watchOS SDK 产出未签名 MathWatch.app。
# 背景：Xcode 16 命令行构建 application.watchapp2 时，CopyAndPreserveArchs 与 Ld
# 会争用同一可执行文件输出并报 "Multiple commands produce"，因此项目使用
# type: application（见 project.yml）。这套参数已在 macOS 15 / Xcode 16.4 上验证通过。
set -euo pipefail
cd "$(dirname "$0")/.."

rm -rf build
xcodebuild \
  -project MathWatch.xcodeproj \
  -scheme MathWatch \
  -configuration Release \
  -sdk watchos \
  -derivedDataPath build \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY= \
  ONLY_ACTIVE_ARCH=YES \
  DISABLE_DIAMOND_PROBLEM_DIAGNOSTIC=YES \
  build

APP=$(find build -name "MathWatch.app" -type d | head -n 1 || true)
if [ -z "$APP" ]; then
  echo "未产出 MathWatch.app" >&2
  exit 1
fi
echo "成功产出: $APP"
echo "---- products ----"
find build -maxdepth 7 -name "MathWatch.app" -type d -print
