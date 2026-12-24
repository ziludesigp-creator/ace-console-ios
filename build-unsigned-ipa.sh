#!/usr/bin/env bash
# 在 macOS + Xcode 环境里编出未签名 IPA（GitHub Actions 或本机都能跑）
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
OUT="$ROOT/build"
APP="$OUT/ACEConsole.app"
IPA="$OUT/ACEConsole-iOS-v1.0.0-unsigned.ipa"

rm -rf "$OUT"
mkdir -p "$APP"

if ! xcrun --sdk iphoneos --show-sdk-path >/dev/null 2>&1; then
  echo "找不到 iOS SDK：先装 Xcode 并 xcode-select -s /Applications/Xcode.app" >&2
  exit 1
fi

SDK="$(xcrun --sdk iphoneos --show-sdk-path)"
echo "SDK: $SDK"
xcodebuild -version || true

echo "== 编译 Swift 源码"
xcrun --sdk iphoneos swiftc \
  -sdk "$SDK" \
  -target arm64-apple-ios15.0 \
  -swift-version 5 \
  -O \
  -parse-as-library \
  -framework SwiftUI \
  -framework UIKit \
  -framework WebKit \
  -framework Foundation \
  "$ROOT"/Sources/*.swift \
  -o "$APP/ACEConsole"

# 图标：仓库里存的是 base64 文本，第一次构建时还原成 png
for f in "$ROOT"/Resources/*.b64; do
  [ -e "$f" ] || continue
  out="${f%.b64}"
  [ -e "$out" ] || python3 -c "import base64,sys;open(sys.argv[1],'wb').write(base64.b64decode(open(sys.argv[2]).read()))" "$out" "$f"
done

# 没有现成的小图标就从 1024 缩（macOS 自带 sips）
ICON="$ROOT/Resources/AppIcon1024.png"
if [ -e "$ICON" ]; then
  if [ ! -e "$ROOT/Resources/AppIcon60x60@2x.png" ]; then
    sips -z 120 120 "$ICON" --out "$ROOT/Resources/AppIcon60x60@2x.png" >/dev/null 2>&1 || true
  fi
  if [ ! -e "$ROOT/Resources/AppIcon60x60@3x.png" ]; then
    sips -z 180 180 "$ICON" --out "$ROOT/Resources/AppIcon60x60@3x.png" >/dev/null 2>&1 || true
  fi
fi

echo "== 组装 .app"
cp "$ROOT/Resources/Info.plist" "$APP/Info.plist"
for f in "$ROOT"/Resources/*.png; do
  [ -e "$f" ] && cp "$f" "$APP/"
done
printf 'APPL????' > "$APP/PkgInfo"

if command -v codesign >/dev/null 2>&1; then
  echo "== ad-hoc 签名"
  codesign -f -s - "$APP" || true
fi

echo "== 打包 IPA"
mkdir -p "$OUT/Payload"
cp -R "$APP" "$OUT/Payload/"
if [ -e "$ROOT/Resources/AppIcon1024.png" ]; then
  cp "$ROOT/Resources/AppIcon1024.png" "$OUT/iTunesArtwork"
fi
( cd "$OUT" && zip -qry "$IPA" Payload iTunesArtwork )

echo "== 产物: $IPA"
ls -lh "$IPA"
