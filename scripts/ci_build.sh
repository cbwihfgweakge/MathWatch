#!/usr/bin/env bash
# macOS CI 构建：分别编译 iOS 宿主 App 与 watchOS App，再手动组装成
# Payload/MathWatch.app/Watch/MathWatchWatch.app 的标准双 App 结构。
#
# 背景：上一版只产出裸 watchOS App，装到 iPhone 既无图标也不会推送到手表。
# 现在由 iOS App 承载 Watch App，watch app 的 Info.plist 里带
# WKCompanionAppBundleIdentifier = iOS 宿主 Bundle ID，iPhone 才会把它分发给配对手表。
set -euo pipefail
cd "$(dirname "$0")/.."

rm -rf build dist
mkdir -p build dist

COMMON=(
  -project MathWatch.xcodeproj
  -configuration Release
  CODE_SIGNING_ALLOWED=NO
  CODE_SIGNING_REQUIRED=NO
  CODE_SIGN_IDENTITY=
  ONLY_ACTIVE_ARCH=YES
  DISABLE_DIAMOND_PROBLEM_DIAGNOSTIC=YES
)

echo "==== [1/3] 编译 watchOS App ===="
xcodebuild "${COMMON[@]}" \
  -scheme MathWatchWatch \
  -sdk watchos \
  -derivedDataPath build/watch \
  build

echo "==== [2/3] 编译 iOS 宿主 App ===="
xcodebuild "${COMMON[@]}" \
  -scheme MathWatchPhone \
  -sdk iphoneos \
  -derivedDataPath build/ios \
  build

find_app() {
  local root="$1" name="$2" a
  a=$(find "$root" -path "*Release-*" -name "$name" -type d | head -n 1 || true)
  if [ -z "$a" ]; then
    a=$(find "$root" -name "$name" -type d | head -n 1 || true)
  fi
  printf '%s' "$a"
}

WATCH_APP=$(find_app build/watch MathWatchWatch.app)
IOS_APP=$(find_app build/ios MathWatch.app)

if [ -z "$WATCH_APP" ] || [ -z "$IOS_APP" ]; then
  echo "未找到产物: WATCH_APP=$WATCH_APP IOS_APP=$IOS_APP" >&2
  find build -maxdepth 7 -name "*.app" -type d -print
  exit 1
fi
echo "watchOS: $WATCH_APP"
echo "iOS    : $IOS_APP"

echo "==== [3/3] 组装 Watch/ 目录 ===="
cp -R "$IOS_APP" dist/MathWatch.app
cp -R "$WATCH_APP" dist/MathWatchWatch.app
mkdir -p dist/MathWatch.app/Watch
cp -R "$WATCH_APP" dist/MathWatch.app/Watch/

# 备用包做成「独立 watchOS App」：移除对 iOS 宿主的依赖声明，
# 这样可用 Xcode / Apple Configurator 直接把它装到手表。
plutil -remove WKCompanionAppBundleIdentifier dist/MathWatchWatch.app/Info.plist

test -f dist/MathWatch.app/MathWatch || { echo "iOS 可执行文件缺失" >&2; exit 1; }
test -f dist/MathWatch.app/Watch/MathWatchWatch.app/MathWatchWatch || {
  echo "Watch App 可执行文件缺失" >&2; exit 1;
}
plutil -p dist/MathWatch.app/Watch/MathWatchWatch.app/Info.plist | grep -q WKCompanionAppBundleIdentifier || {
  echo "Watch App 缺少 WKCompanionAppBundleIdentifier" >&2; exit 1;
}
echo "组装完成，dist 文件清单："
find dist -maxdepth 4 -type f | sort
