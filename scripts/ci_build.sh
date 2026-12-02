#!/usr/bin/env bash
# 在 macOS CI 上找出能产出 MathWatch.app 的构建组合。
# Xcode 16 对 watchOS 独立 app 存在 CopyAndPreserveArchs 与 Ld 重复输出的冲突，
# 因此依次尝试多种 project type / 签名方式 / 构建动作。
set -euo pipefail
cd "$(dirname "$0")/.."

APP=""

attempt() {
  local label="$1"; shift
  echo "==== 尝试: $label ===="
  rm -rf build
  if xcodebuild "$@"; then
    local candidate
    candidate=$(find build -name "MathWatch.app" -type d | head -n 1 || true)
    if [ -n "$candidate" ]; then
      APP="$candidate"
      echo "成功产出: $APP"
      return 0
    fi
  fi
  echo "该组合未产出 .app"
  return 1
}

BASE=(
  -project MathWatch.xcodeproj
  -configuration Release
  -sdk watchos
  CODE_SIGNING_REQUIRED=NO
  ONLY_ACTIVE_ARCH=YES
  DISABLE_DIAMOND_PROBLEM_DIAGNOSTIC=YES
)

# A: watchapp2 + 完全不签名
attempt "A watchapp2 unsigned" "${BASE[@]}" \
  -scheme MathWatch -derivedDataPath build \
  CODE_SIGNING_ALLOWED=NO CODE_SIGN_IDENTITY= build || true

# B: watchapp2 + ad-hoc 身份（走签名流程，可能避开重复输出）
if [ -z "$APP" ]; then
  attempt "B watchapp2 ad-hoc identity" "${BASE[@]}" \
    -scheme MathWatch -derivedDataPath build \
    CODE_SIGNING_ALLOWED=YES CODE_SIGN_IDENTITY=- build || true
fi

# C: 改用普通 application 产品类型（去掉 watchOS 专属构建阶段）
if [ -z "$APP" ]; then
  cp project.yml /tmp/project.watchapp2.yml
  sed 's/type: application.watchapp2/type: application/' /tmp/project.watchapp2.yml > project.yml
  xcodegen generate --spec project.yml
  attempt "C plain application unsigned" "${BASE[@]}" \
    -scheme MathWatch -derivedDataPath build \
    CODE_SIGNING_ALLOWED=NO CODE_SIGN_IDENTITY= build || true
fi

# D: archive 动作（构建流程不同）
if [ -z "$APP" ]; then
  attempt "D plain application archive" "${BASE[@]}" \
    -scheme MathWatch -archivePath build/MathWatch.xcarchive \
    CODE_SIGNING_ALLOWED=NO CODE_SIGN_IDENTITY= archive || true
fi

if [ -z "$APP" ]; then
  echo "所有构建组合均失败"
  exit 1
fi

echo "---- products ----"
find build -maxdepth 7 -name "MathWatch.app" -type d -print
