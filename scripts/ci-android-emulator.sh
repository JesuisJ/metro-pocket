#!/bin/sh
# Android emulator checks on a GitHub-hosted Ubuntu runner (TASK 015-C).
#   sh scripts/ci-android-emulator.sh        # exit 0 only if the emulator booted and scripts/test-android.sh passed
# Same emulator as the Mac review AVD (docs/ANDROID_ENV.md): API 36 "default" x86_64 image, pixel_7 profile,
# hardware keyboard on. Then the unchanged local suite scripts/test-android.sh runs against it (Compose UI tests,
# process kill / relaunch, Back key, running clock, screenshots, crash log, input readiness incl. System UI ANR).
# Needs KVM (/dev/kvm); the workflow opens it to the runner user. No secrets, nothing personal is typed.
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
: "${ANDROID_HOME:?set ANDROID_HOME}"; : "${METRO_POCKET_ANDROID_BUILD:?set METRO_POCKET_ANDROID_BUILD}"
. "$ROOT/scripts/android-env.sh"
AVD=metro_pocket_api36
IMG="system-images;android-36;default;x86_64"
LOGS="$METRO_POCKET_ANDROID_BUILD/emulator"
mkdir -p "$LOGS"
die() { echo "ERROR: $*"; exit 1; }

echo "== KVM"
[ -r /dev/kvm ] && [ -w /dev/kvm ] || die "/dev/kvm is not usable by $(id -un): no hardware acceleration"
"$ANDROID_HOME/emulator/emulator" -accel-check 2>&1 | tail -2 || true

echo "== Emulator and system image (same image as the Mac AVD)"
SDKM="$ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager"
"$SDKM" --install "emulator" "platform-tools" "$IMG" > "$LOGS/sdkmanager.txt" 2>&1 || { tail -20 "$LOGS/sdkmanager.txt"; die "sdkmanager"; }
echo no | avdmanager create avd -f -n "$AVD" -k "$IMG" -d pixel_7 > "$LOGS/avdmanager.txt" 2>&1 || { cat "$LOGS/avdmanager.txt"; die "avdmanager"; }
CFG="$ANDROID_USER_HOME/avd/$AVD.avd/config.ini"
[ -f "$CFG" ] || CFG="$HOME/.android/avd/$AVD.avd/config.ini"
# Replace (not append) the keys we set, so config.ini holds one value per key.
sed -i -E '/^(hw\.keyboard|hw\.ramSize|hw\.gpu\.enabled|hw\.gpu\.mode|hw\.cpu\.ncore)=/d' "$CFG"
printf 'hw.keyboard=yes\nhw.ramSize=3072\nhw.cpu.ncore=%s\nhw.gpu.enabled=yes\nhw.gpu.mode=swiftshader_indirect\n' "$(nproc)" >> "$CFG"
grep -E '^(hw.keyboard|hw.ramSize|hw.cpu.ncore|hw.gpu|hw.lcd.width|hw.lcd.height|image.sysdir)' "$CFG"

# boot: start the emulator headless (no snapshot, so every boot is a cold boot) and wait for sys.boot_completed.
boot() {
  nohup emulator -avd "$AVD" -no-window -no-audio -no-boot-anim -no-snapshot -gpu swiftshader_indirect -no-metrics \
    > "$LOGS/emulator-$1.txt" 2>&1 &
  EMU=$!
  adb wait-for-device
  t=0
  until [ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ]; do
    t=$((t + 2)); [ $t -ge 360 ] && { tail -30 "$LOGS/emulator-$1.txt"; die "boot not completed after 360 s"; }
    kill -0 $EMU 2>/dev/null || { tail -30 "$LOGS/emulator-$1.txt"; die "emulator process exited"; }
    sleep 2
  done
  echo "boot $1 completed after about ${t} s"
}
# System UI "isn't responding" right after a cold boot is an emulator problem (TASK 011-E), not an app result.
# scripts/test-android.sh stops in that case without running anything. In CI the emulator is then restarted once
# (a new cold boot) before the suite starts; the suite's own readiness check is unchanged.
sysui_anr() {
  i=0
  while [ $i -lt 90 ]; do
    adb shell dumpsys window 2>/dev/null | grep -m1 'mCurrentFocus=' | grep -qiE 'Not Responding|isn.t responding' && return 0
    d="$(adb shell dumpsys input_method 2>/dev/null)"
    echo "$d" | grep -q 'mBoundToMethod=true' && [ $i -ge 10 ] && return 1
    sleep 1; i=$((i + 1))
  done
  return 1
}
stop_emu() {
  adb emu kill > /dev/null 2>&1
  i=0; while kill -0 $EMU 2>/dev/null; do i=$((i + 1)); [ $i -gt 30 ] && { kill $EMU; break; }; sleep 1; done
}

echo "== Boot (headless, no snapshot)"
boot 1
if sysui_anr; then
  echo "System UI ANR after cold boot 1 (emulator problem, not an app result): restarting the emulator once"
  adb exec-out screencap -p > "$LOGS/sysui-anr-boot1.png" 2>/dev/null || true
  stop_emu
  boot 2
fi
adb shell getprop ro.build.version.sdk; adb shell wm size

echo "== Full Android suite (scripts/test-android.sh, unchanged)"
sh "$ROOT/scripts/test-android.sh"
CODE=$?
adb logcat -d > "$LOGS/logcat.txt" 2>/dev/null
adb logcat -d -b crash > "$LOGS/logcat-crash.txt" 2>/dev/null

echo "== Clean up the emulator"
stop_emu
kill -0 $EMU 2>/dev/null && echo "emulator still running" || echo "emulator stopped"
exit $CODE
