#!/bin/sh
# Android checks that need no emulator (TASK 011-C): used by .github/workflows/android.yml, also runnable on the Mac
# after `. scripts/android-env.sh`. The Compose UI tests on the emulator stay in scripts/test-android.sh (local).
# Steps: core JVM tests (incl. the shared sweep) · debug APK · instrumentation test APK (compiles the UI tests) ·
#        APK content: no INTERNET permission, SDK levels, label, shared/ files byte-identical.
# Gradle checks every downloaded dependency against apps/android/gradle/verification-metadata.xml (SHA-256).
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
P="$ROOT/apps/android"
: "${METRO_POCKET_ANDROID_BUILD:?set METRO_POCKET_ANDROID_BUILD (build output folder)}"
: "${ANDROID_HOME:?set ANDROID_HOME}"
OUT="$METRO_POCKET_ANDROID_BUILD/metro-pocket"
PKG=io.github.jesuisj.metropocket.android
APK="$OUT/app/outputs/apk/debug/app-debug.apk"
TEST_APK="$OUT/app/outputs/apk/androidTest/debug/app-debug-androidTest.apk"
PASS=0; FAIL=0
check() { if eval "$2"; then echo "PASS  $1"; PASS=$((PASS+1)); else echo "FAIL  $1"; FAIL=$((FAIL+1)); fi; }
TMP="$(mktemp -d)"

echo "== 1. Gradle: core tests, debug APK, instrumentation test APK"
"$P/gradlew" -p "$P" --console=plain --no-daemon :core:test :app:assembleDebug :app:assembleDebugAndroidTest > "$TMP/build.log" 2>&1
CODE=$?
[ $CODE -ne 0 ] && tail -40 "$TMP/build.log"
check "gradle :core:test :app:assembleDebug :app:assembleDebugAndroidTest exit code 0" "[ $CODE -eq 0 ]"
python3 -I - "$OUT/core/test-results/test" > "$TMP/core.txt" <<'PY'
import glob, sys, xml.etree.ElementTree as ET
t = f = e = s = 0
for x in glob.glob(sys.argv[1] + "/*.xml"):
    r = ET.parse(x).getroot(); t += int(r.get('tests')); f += int(r.get('failures')); e += int(r.get('errors')); s += int(r.get('skipped'))
print(t, f, e, s)
PY
read CT CF CE CS < "$TMP/core.txt"
check "core tests: $CT run, $CF failures, $CE errors, $CS skipped" "[ $CT -gt 60 ] && [ $CF -eq 0 ] && [ $CE -eq 0 ] && [ $CS -eq 0 ]"
check "shared sweep test ran and passed (SweepTest)" "grep -q 'tests=\"1\" skipped=\"0\" failures=\"0\" errors=\"0\"' '$OUT'/core/test-results/test/TEST-*SweepTest.xml"
check "instrumentation test APK built" "[ -s '$TEST_APK' ]"

echo "== 2. APK content"
check "debug APK built" "[ -s '$APK' ]"
AAPT="$(ls -d "$ANDROID_HOME"/build-tools/*/aapt2 2>/dev/null | sort -V | tail -1)"
"$AAPT" dump permissions "$APK" > "$TMP/perm.txt" 2>&1
check "no INTERNET permission in the APK" "[ -s '$APK' ] && grep -q '^package:' '$TMP/perm.txt' && ! grep -q 'android.permission.INTERNET' '$TMP/perm.txt'"
"$AAPT" dump badging "$APK" > "$TMP/badging.txt" 2>&1
check "package $PKG, targetSdk 36, minSdk 26" "grep -q \"name='$PKG'\" '$TMP/badging.txt' && grep -q \"targetSdkVersion:'36'\" '$TMP/badging.txt' && grep -q \"minSdkVersion:'26'\" '$TMP/badging.txt'"
check "launcher label is Métro Pocket" "grep -q \"application-label:'Métro Pocket'\" '$TMP/badging.txt'"
SAME=1
for f in "$ROOT"/shared/test-fixtures/*.json; do unzip -p "$APK" "assets/fixtures/$(basename "$f")" | cmp -s - "$f" || SAME=0; done
unzip -p "$APK" assets/translations/strings.json | cmp -s - "$ROOT/shared/translations/strings.json" || SAME=0
unzip -p "$APK" assets/tokens/tokens.json | cmp -s - "$ROOT/shared/design-tokens/tokens.json" || SAME=0
for f in "$ROOT"/design/assets/fonts/*.ttf "$ROOT"/design/assets/fonts/OFL-*.txt; do unzip -p "$APK" "assets/fonts/$(basename "$f")" | cmp -s - "$f" || SAME=0; done
check "bundled fixtures (10), strings, tokens, fonts + OFL are byte-identical to shared/ and design/" "[ $SAME -eq 1 ] && [ \$(unzip -l '$APK' | grep -c 'assets/fixtures/') -eq 10 ]"

rm -rf "$TMP"
echo "ANDROID CI: $PASS passed, $FAIL failed"
[ $FAIL -eq 0 ]
