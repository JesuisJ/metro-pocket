#!/bin/sh
# Métro Pocket Android (apps/android): build, unit tests, install and launch on the emulator.
#   sh scripts/android-app.sh run [SCENARIO]   # boots the emulator if needed, builds the APK if missing,
#                                              # installs (keeps app data) and launches; optional DEMO scenario, e.g. READY
#   sh scripts/android-app.sh build            # core unit tests + debug APK
#   sh scripts/android-app.sh emulator         # boot the existing AVD metro_pocket_api36 if it is not running
# Exit code 0 only when the step really succeeded (for run: the app process is alive and in front).
# All Gradle outputs live outside the iCloud-synced Desktop (~/Library/Caches/metro-pocket/android).
# Never wipes data: install uses -r (keep data), the AVD is started without -wipe-data.
set -eu
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
. "$ROOT/scripts/android-env.sh"
P="$ROOT/apps/android"
OUT="$METRO_POCKET_ANDROID_BUILD/metro-pocket"
APK="$OUT/app/outputs/apk/debug/app-debug.apk"
PKG=io.github.jesuisj.metropocket.android
AVD=metro_pocket_api36
BOOT_TIMEOUT=300   # seconds; a cold boot took 58–93 s on this Mac
mkdir -p "$OUT"
gradle() { "$P/gradlew" -p "$P" --project-cache-dir "$OUT/.gradle" -Pkotlin.project.persistent.dir="$OUT/.kotlin" --console=plain "$@"; }
die() { echo "ERROR: $*" >&2; exit 1; }
device_ready() { [ "$(adb get-state 2>/dev/null)" = device ]; }

boot_emulator() {
  command -v adb >/dev/null || die "adb not found in $ANDROID_HOME/platform-tools (see docs/ANDROID_ENV.md)"
  command -v emulator >/dev/null || die "emulator not found in $ANDROID_HOME/emulator (see docs/ANDROID_ENV.md)"
  adb start-server >/dev/null 2>&1 || true
  if device_ready; then
    echo "Emulator already running: $(adb get-serialno)"
  elif pgrep -f "qemu-system.*-avd $AVD" >/dev/null 2>&1 || pgrep -f "emulator.*-avd $AVD" >/dev/null 2>&1; then
    echo "Emulator $AVD is starting (process found), waiting for it…"
  else
    emulator -list-avds 2>/dev/null | grep -qx "$AVD" || die "AVD $AVD not found (emulator -list-avds)"
    echo "Starting emulator $AVD (a window opens; first boot takes about 1–2 minutes)…"
    nohup emulator -avd "$AVD" -no-boot-anim -no-snapshot-save -no-metrics \
      > "$METRO_POCKET_ANDROID_BUILD/emulator.log" 2>&1 &
  fi
  t=0
  until device_ready && [ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ]; do
    [ $t -ge $BOOT_TIMEOUT ] && die "emulator did not finish booting in ${BOOT_TIMEOUT}s; see $METRO_POCKET_ANDROID_BUILD/emulator.log"
    if [ $t -gt 10 ] && ! pgrep -f "qemu-system" >/dev/null 2>&1 && ! device_ready; then
      tail -5 "$METRO_POCKET_ANDROID_BUILD/emulator.log" >&2 || true
      die "the emulator process exited; see $METRO_POCKET_ANDROID_BUILD/emulator.log"
    fi
    sleep 3; t=$((t + 3))
  done
  adb shell input keyevent KEYCODE_WAKEUP >/dev/null 2>&1 || true
  adb shell wm dismiss-keyguard >/dev/null 2>&1 || true
  echo "Emulator ready (Android $(adb shell getprop ro.build.version.release | tr -d '\r'))"
  keyboard_setup
}

# Typing for review (TASK 008-E): the AVD has a hardware keyboard (Mac keys), so Android hides the on-screen
# keyboard by default. Keep both: on-screen keyboard shown with the hardware one, AOSP keyboard with
# English (US) + French (AZERTY, long-press e → é è ê ë). Only these Android settings are touched.
IME=com.android.inputmethod.latin/.LatinIME
IME_EN=-921088104          # subtypeId 0xc9194f98, en_US (res/xml/method.xml of LatinIME)
IME_FR=843948332           # subtypeId 0x324da12c, fr
keyboard_setup() {
  [ "$(adb shell settings get secure show_ime_with_hard_keyboard | tr -d '\r')" = 1 ] || {
    adb shell settings put secure show_ime_with_hard_keyboard 1; echo "On-screen keyboard: shown together with the Mac keyboard"; }
  if ! adb shell settings get secure enabled_input_methods | grep -q "$IME;.*$IME_FR"; then
    adb shell settings put secure enabled_input_methods "$IME\;$IME_EN\;$IME_FR"
    adb shell settings put secure selected_input_method_subtype "$IME_FR"
    echo "On-screen keyboard: French (AZERTY) + English, switch with the globe key"
  fi
}

case "${1:-run}" in
  build)
    gradle :core:test :app:assembleDebug
    echo "APK: $APK" ;;
  emulator)
    boot_emulator ;;
  run)
    boot_emulator
    if [ ! -f "$APK" ]; then
      echo "APK not built yet, building (sh scripts/android-app.sh build)…"
      gradle :app:assembleDebug
    fi
    echo "Installing $APK (app data is kept)…"
    adb install -r "$APK" | tail -1
    adb shell pm path "$PKG" >/dev/null 2>&1 || die "install failed: package $PKG not found on the device"
    echo "Launching Métro Pocket…"
    if [ -n "${2:-}" ]; then
      adb shell am start -W -n "$PKG/.MainActivity" --es scenario "$2" | grep -E "Status|Error" || true
    else
      adb shell am start -W -n "$PKG/.MainActivity" | grep -E "Status|Error" || true
    fi
    sleep 2
    [ -n "$(adb shell pidof "$PKG" | tr -d '\r')" ] || die "the app process is not running (check: adb logcat -b crash)"
    adb shell dumpsys activity activities | grep -q "topResumedActivity.*$PKG" || die "the app is not in front"
    echo "OK: Métro Pocket is running on $(adb get-serialno)" ;;
  *) echo "usage: $0 run [SCENARIO] | build | emulator"; exit 2 ;;
esac
