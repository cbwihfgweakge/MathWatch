#!/usr/bin/env bash
# 在 macOS + Xcode 15+ 上一键生成「iOS 宿主 + 内嵌 Watch App」的未签名 IPA。
# 产物：MathWatch.ipa（装到 iPhone）、MathWatch-watchos.ipa（可直接装到手表）。
set -euo pipefail
cd "$(dirname "$0")"

if ! command -v xcodegen >/dev/null 2>&1; then
  echo "缺少 XcodeGen，请先执行: brew install xcodegen" >&2
  exit 1
fi
if ! command -v xcodebuild >/dev/null 2>&1; then
  echo "缺少 Xcode 命令行工具，请安装 Xcode 并执行: sudo xcode-select -s /Applications/Xcode.app" >&2
  exit 1
fi

echo "[1/3] 生成 Xcode 工程"
xcodegen generate --spec project.yml

echo "[2/3] 编译 iOS 宿主 + watchOS App 并组装"
bash scripts/ci_build.sh

echo "[3/3] 打包 IPA"
APP=dist/MathWatch.app
rm -rf Payload MathWatch.ipa watchipa MathWatch-watchos.ipa
mkdir -p Payload
cp -R "$APP" Payload/
zip -qry MathWatch.ipa Payload

mkdir -p watchipa/Payload
cp -R dist/MathWatchWatch.app watchipa/Payload/
(cd watchipa && zip -qry ../MathWatch-watchos.ipa Payload)

unzip -t MathWatch.ipa | tail -n 2
unzip -t MathWatch-watchos.ipa | tail -n 2
echo "---- 主 IPA 结构 ----"
unzip -l MathWatch.ipa | grep -E 'Payload/MathWatch.app/(Info.plist|MathWatch|Watch/)' | head -20 || true
ls -lh MathWatch.ipa MathWatch-watchos.ipa
echo "完成：$(pwd)/MathWatch.ipa（未签名，签名请自行处理）"
