#!/bin/sh
# Builds apps/macos/build/MetroPocket.app (Swift + SwiftUI, native, no WebView).
# Steps: swift build -c release → Contents/MacOS + Info.plist + resource bundles + OFL licences → ad-hoc signature.
# No developer account, no notarization: the app is for local review only.
set -eu
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PKG="$ROOT/apps/macos"
APP="$PKG/build/MetroPocket.app"
cd "$PKG"
swift build -c release --product MetroPocket
BIN="$(swift build -c release --show-bin-path)"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources/Licenses"
cp "$BIN/MetroPocket" "$APP/Contents/MacOS/MetroPocket"
cp "$PKG/Support/Info.plist" "$APP/Contents/Info.plist"
printf 'APPL????' > "$APP/Contents/PkgInfo"
for b in MetroPocket_MetroPocketCore.bundle MetroPocket_MetroPocketUI.bundle; do
  cp -R "$BIN/$b" "$APP/Contents/Resources/$b"
done
cp "$ROOT"/design/assets/fonts/OFL-*.txt "$ROOT/LICENSE" "$APP/Contents/Resources/Licenses/"
xattr -cr "$APP"   # Finder metadata breaks codesign
codesign --force --sign - --timestamp=none "$APP"
codesign --verify --strict "$APP"
plutil -lint "$APP/Contents/Info.plist" >/dev/null
echo "BUILT: apps/macos/build/MetroPocket.app"
