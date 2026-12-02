#!/usr/bin/env bash
# 在 macOS 上用 p12 + mobileprovision 对「iOS 宿主 + 内嵌 Watch App」IPA 做完整签名。
#
# 关键：必须【先签 Watch/ 里的嵌套 App，再签外层 iOS App】，并且两个 .app 都要
# 嵌入描述文件。很多第三方签名工具只签外层 App，漏掉 Watch/ 里的 App，
# 这正是手表安装时报「无法验证完整性」的常见原因之一。
#
# 用法（macOS + Xcode 命令行工具）：
#   sign_ipa.sh <未签名.ipa> <证书.p12> <p12密码> <描述文件.mobileprovision> <输出.ipa>
#
# 描述文件为「精确 App ID」时，两个 App 的 Bundle ID 会统一改成该 App ID
# （Ad Hoc 精确 profile 只能匹配一个 ID）；为「通配符 App ID」时保留原 Bundle ID。
set -euo pipefail

if [ "$#" -ne 5 ]; then
  echo "用法: $0 <unsigned.ipa> <cert.p12> <p12-password> <profile.mobileprovision> <output.ipa>" >&2
  exit 1
fi
for cmd in security codesign openssl plutil unzip zip; do
  command -v "$cmd" >/dev/null 2>&1 || { echo "缺少 $cmd（本脚本需 macOS）" >&2; exit 1; }
done

abs() { python3 -c "import os,sys;print(os.path.abspath(sys.argv[1]))" "$1"; }
IPA=$(abs "$1")
P12=$(abs "$2")
P12PASS="$3"
PROFILE=$(abs "$4")
OUT=$(abs "$5")

WORK=$(mktemp -d)
KC="$WORK/build.keychain-db"
cleanup() {
  security delete-keychain "$KC" >/dev/null 2>&1 || true
  rm -rf "$WORK"
}
trap cleanup EXIT

echo "==== [1/6] 解析描述文件 ===="
if ! openssl smime -verify -inform der -in "$PROFILE" -noverify -out "$WORK/profile.plist" 2>/dev/null; then
  python3 - "$PROFILE" "$WORK/profile.plist" <<'PY'
import sys
b = open(sys.argv[1], 'rb').read()
i = b.find(b'<?xml')
j = b.find(b'</plist>')
assert i >= 0 and j > i, '无法从描述文件提取 plist'
open(sys.argv[2], 'wb').write(b[i:j+8])
PY
fi
APP_ID=$(plutil -extract Entitlements.application-identifier raw "$WORK/profile.plist")
TEAM=$(plutil -extract TeamIdentifier.0 raw "$WORK/profile.plist")
BUNDLE_ID=${APP_ID#*.}
plutil -extract Entitlements xml1 -o "$WORK/ent.plist" "$WORK/profile.plist"
echo "  Team          = $TEAM"
echo "  App ID        = $APP_ID"
echo "  Bundle ID     = $BUNDLE_ID"
MW_PROFILE_PLIST="$WORK/profile.plist" python3 -c "
import os, plistlib
d = plistlib.load(open(os.environ['MW_PROFILE_PLIST'], 'rb'))
dev = d.get('ProvisionedDevices') or []
n = len(dev) if dev else ('全部设备' if d.get('ProvisionsAllDevices') else 0)
print('  已注册设备数  = %s' % n)
"

if [[ "$BUNDLE_ID" == *"*"* ]]; then
  KEEP_BUNDLE=1
  echo "  描述文件为通配符 App ID：保留原 Bundle ID"
else
  KEEP_BUNDLE=0
  echo "  描述文件为精确 App ID：两个 App 的 Bundle ID 统一为 $BUNDLE_ID"
fi

echo "==== [2/6] 导入证书到临时钥匙串 ===="
KCPASS=$(openssl rand -hex 16)
security create-keychain -p "$KCPASS" "$KC"
security set-keychain-settings -lut 3600 "$KC"
security unlock-keychain -p "$KCPASS" "$KC"

# macOS 的 security 只认 3DES/RC2 + SHA1 的 p12；OpenSSL 3 导出的
# PBES2/AES-256/SHA256 格式会报 "MAC verification failed"。失败时自动转换。
IMPORT_P12="$P12"
if ! security import "$P12" -k "$KC" -P "$P12PASS" -T /usr/bin/codesign -A 2>/dev/null; then
  echo "  原 p12 为新式加密，转换为 3DES + SHA1 兼容格式后重试"
  openssl pkcs12 -in "$P12" -passin "pass:$P12PASS" -nocerts -nodes -out "$WORK/key.pem" 2>/dev/null
  openssl pkcs12 -in "$P12" -passin "pass:$P12PASS" -clcerts -nokeys -out "$WORK/cert.pem" 2>/dev/null
  openssl pkcs12 -export -inkey "$WORK/key.pem" -in "$WORK/cert.pem" \
    -keypbe PBE-SHA1-3DES -certpbe PBE-SHA1-3DES -macalg sha1 \
    -out "$WORK/compat.p12" -passout "pass:$P12PASS"
  IMPORT_P12="$WORK/compat.p12"
  security import "$IMPORT_P12" -k "$KC" -P "$P12PASS" -T /usr/bin/codesign -A
fi
security set-key-partition-list -S apple-tool:,apple:,codesign: -s -k "$KCPASS" "$KC" >/dev/null 2>&1 || true
ORIG=$(security list-keychains -d user | tr -d '"' | tr '\n' ' ')
security list-keychains -d user -s "$KC" $ORIG
IDENTITY=$(security find-identity -v -p codesigning "$KC" | head -n 1 | sed -E 's/.*"([^"]+)".*/\1/')
if [ -z "$IDENTITY" ] || \
   [[ "$IDENTITY" != *"iPhone"* && "$IDENTITY" != *"Apple Development"* && "$IDENTITY" != *"Apple Distribution"* ]]; then
  echo "未找到可用的代码签名身份（p12 密码或证书内容可能有误）" >&2
  security find-identity -v -p codesigning "$KC" >&2
  exit 1
fi
echo "  签名身份 = $IDENTITY"

echo "==== [3/6] 解包并改写 Bundle ID / 嵌入描述文件 ===="
unzip -q "$IPA" -d "$WORK"
IOS_APP=$(find "$WORK/Payload" -maxdepth 1 -name "*.app" -type d | head -n 1)
[ -n "$IOS_APP" ] || { echo "IPA 中没有 .app" >&2; exit 1; }
WATCH_APP=$(find "$IOS_APP/Watch" -maxdepth 1 -name "*.app" -type d 2>/dev/null | head -n 1 || true)
cp "$PROFILE" "$IOS_APP/embedded.mobileprovision"
if [ -n "$WATCH_APP" ]; then
  cp "$PROFILE" "$WATCH_APP/embedded.mobileprovision"
fi
if [ "$KEEP_BUNDLE" = "0" ]; then
  plutil -replace CFBundleIdentifier -string "$BUNDLE_ID" "$IOS_APP/Info.plist"
  if [ -n "$WATCH_APP" ]; then
    plutil -replace CFBundleIdentifier -string "$BUNDLE_ID" "$WATCH_APP/Info.plist"
    if plutil -extract WKCompanionAppBundleIdentifier raw "$WATCH_APP/Info.plist" >/dev/null 2>&1; then
      plutil -replace WKCompanionAppBundleIdentifier -string "$BUNDLE_ID" "$WATCH_APP/Info.plist"
    fi
  fi
fi
echo "  iOS App    : $IOS_APP"
echo "  Watch App  : ${WATCH_APP:-<无>}"

echo "==== [4/6] 先签 Watch App，再签 iOS App ===="
if [ -n "$WATCH_APP" ]; then
  codesign --force --sign "$IDENTITY" --entitlements "$WORK/ent.plist" \
    --timestamp=none "$WATCH_APP"
  echo "  Watch App 已签名"
fi
codesign --force --sign "$IDENTITY" --entitlements "$WORK/ent.plist" \
  --timestamp=none "$IOS_APP"
echo "  iOS App 已签名"

echo "==== [5/6] 验证签名 ===="
codesign --verify --deep --strict --verbose=2 "$IOS_APP" 2>&1 | tail -n 10
codesign -d --entitlements - "$IOS_APP" 2>&1 | head -n 12
echo "  签名结构："
find "$IOS_APP" -maxdepth 3 -name '_CodeSignature' -o -name 'embedded.mobileprovision' | sed "s|$WORK/||"

echo "==== [6/6] 重新打包 ===="
rm -f "$OUT"
(cd "$WORK" && zip -qry "$OUT" Payload)
unzip -t "$OUT" | tail -n 2
ls -lh "$OUT"
echo "签名完成：${OUT}（未做设备实机验证）"
