#!/bin/sh
# Builds the iOS app (Swift + SwiftUI, native) for the iOS Simulator, installs and launches it.
# Usage: sh scripts/build-ios-sim.sh [simulator-udid-or-name] [extra launch args…]
# Build output goes to Xcode's default DerivedData (outside the iCloud-synced Desktop: iCloud file
# attributes on the .app break code signing). No Apple Developer account needed: simulator only.
set -eu
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PROJ="$ROOT/apps/ios/MetroPocketiOS.xcodeproj"
DEVICE="${1:-iPhone 17 Pro}"; [ $# -gt 0 ] && shift
UDID=$(xcrun simctl list devices available | grep -F "$DEVICE (" | head -1 | grep -oE '[0-9A-F-]{36}' || true)
[ -z "$UDID" ] && UDID="$DEVICE"
xcrun simctl boot "$UDID" 2>/dev/null || true          # already booted is fine
open -a "$(xcode-select -p)/Applications/Simulator.app" --args -CurrentDeviceUDID "$UDID"
xcodebuild -project "$PROJ" -scheme MetroPocketiOS -configuration Debug \
  -destination "id=$UDID" build -quiet
APP="$(xcodebuild -project "$PROJ" -scheme MetroPocketiOS -configuration Debug -destination "id=$UDID" \
  -showBuildSettings 2>/dev/null | awk -F' = ' '/ TARGET_BUILD_DIR /{d=$2} / WRAPPER_NAME /{w=$2} END{print d"/"w}')"
xcrun simctl install "$UDID" "$APP"
xcrun simctl terminate "$UDID" io.github.jesuisj.metropocket.ios 2>/dev/null || true
xcrun simctl launch "$UDID" io.github.jesuisj.metropocket.ios "$@"
echo "LAUNCHED on $UDID"
