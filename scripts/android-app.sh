#!/bin/sh
# Métro Pocket Android (apps/android): build, unit tests, install and launch on the running emulator.
#   sh scripts/android-app.sh build            # core unit tests + debug APK
#   sh scripts/android-app.sh run [SCENARIO]   # install the APK and launch it (optional DEMO scenario, e.g. READY)
#   sh scripts/android-app.sh emulator         # boot the existing AVD metro_pocket_api36 if it is not running
# All Gradle outputs live outside the iCloud-synced Desktop (~/Library/Caches/metro-pocket/android).
set -eu
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
. "$ROOT/scripts/android-env.sh"
P="$ROOT/apps/android"
OUT="$METRO_POCKET_ANDROID_BUILD/metro-pocket"
APK="$OUT/app/outputs/apk/debug/app-debug.apk"
PKG=io.github.jesuisj.metropocket.android
mkdir -p "$OUT"
gradle() { "$P/gradlew" -p "$P" --project-cache-dir "$OUT/.gradle" -Pkotlin.project.persistent.dir="$OUT/.kotlin" --console=plain "$@"; }

case "${1:-build}" in
  build)
    gradle :core:test :app:assembleDebug
    echo "APK: $APK" ;;
  emulator)
    if adb get-state >/dev/null 2>&1; then echo "emulator already running"; else
      nohup emulator -avd metro_pocket_api36 -no-boot-anim -no-snapshot-save -no-metrics \
        > "$METRO_POCKET_ANDROID_BUILD/emulator.log" 2>&1 &
    fi
    adb wait-for-device
    until [ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ]; do sleep 3; done
    echo "emulator booted" ;;
  run)
    adb wait-for-device
    adb install -r "$APK"
    if [ -n "${2:-}" ]; then
      adb shell am start -W -n "$PKG/.MainActivity" --es scenario "$2"
    else
      adb shell am start -W -n "$PKG/.MainActivity"
    fi ;;
  *) echo "usage: $0 build|emulator|run [SCENARIO]"; exit 2 ;;
esac
