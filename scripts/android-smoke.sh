#!/bin/sh
# Builds / runs the TASK 008-B environment-check app (tools/android-smoke). Not the Métro Pocket MVP.
#   sh scripts/android-smoke.sh build | run
# Every Gradle output lives outside the iCloud-synced Desktop: build dirs (build.gradle.kts),
# the project cache (--project-cache-dir) and Kotlin's persistent dir.
set -eu
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
. "$ROOT/scripts/android-env.sh"
P="$ROOT/tools/android-smoke"
OUT="$METRO_POCKET_ANDROID_BUILD/android-smoke"
mkdir -p "$OUT"
G="$P/gradlew -p $P --project-cache-dir $OUT/.gradle -Pkotlin.project.persistent.dir=$OUT/.kotlin --console=plain"
case "${1:-build}" in
  build) $G :app:assembleDebug ;;
  run)
    APK="$OUT/app/outputs/apk/debug/app-debug.apk"
    adb wait-for-device
    adb install -r "$APK"
    adb shell am start -W -n io.github.jesuisj.metropocket.smoke/.MainActivity ;;
  *) echo "usage: $0 build|run"; exit 2 ;;
esac
