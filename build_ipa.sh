#!/usr/bin/env bash
# 在 macOS + Xcode 15+ 上一键生成未签名 watchOS IPA
set -euo pipefail
cd "$(dirname "$0")"

if ! command -v xcodegen >/dev/null 2>&1; then
  echo "缺少 XcodeGen，请先执行: brew install xcodegen" >&2
  exit 1
fi
if ! command -v xcodebuild >/dev/null 2>&1; then
  echo "缺少 Xcode 命令行工具，请先安装 Xcode 并执行: sudo xcode-select -s /Applications/Xcode.app" >&2
  exit 1
fi

echo "[1/4] 生成 Xcode 工程"
xcodegen generate --spec project.yml

echo "[2/4] 编译 watchOS App（未签名）"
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
  echo "未找到 MathWatch.app，编译失败" >&2
  exit 1
fi

echo "[3/4] 打包 IPA"
rm -rf Payload MathWatch.ipa
mkdir -p Payload
cp -R "$APP" Payload/
zip -qry MathWatch.ipa Payload

echo "[4/4] 校验"
unzip -t MathWatch.ipa | tail -n 2
ls -lh MathWatch.ipa
echo "完成：$(pwd)/MathWatch.ipa（未签名，签名请自行处理）"
