#!/bin/sh
# Full Android verification for Métro Pocket (TASK 008-C). Needs the emulator running (sh scripts/android-app.sh emulator).
#   sh scripts/test-android.sh            → exit 0 only if EVERY step passed
# Steps: core JVM tests · APK build · APK content checks · Compose UI tests on the emulator ·
#        real process kill / relaunch / background checks · running clock and animation · screenshots · crash log.
# Lessons from iOS (TASK 007-C): the exit code is the real result of each tool, the test APK must not stay
# installed, and the app is launched with the same intent as the launcher icon.
# Only fictional data is typed. Temporary emulator settings are restored at the end (checked).
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
. "$ROOT/scripts/android-env.sh"
P="$ROOT/apps/android"
OUT="$METRO_POCKET_ANDROID_BUILD/metro-pocket"
APK="$OUT/app/outputs/apk/debug/app-debug.apk"
PKG=io.github.jesuisj.metropocket.android
EVID="$ROOT/docs/evidence/android"
TMP="$(mktemp -d)"
LOG="$METRO_POCKET_ANDROID_BUILD/test-android.log"
FAIL=0
trap 'rm -rf "$TMP"' EXIT INT TERM   # the settings backup in $TMP never outlives the run
mkdir -p "$EVID" "$OUT"
: > "$LOG"
ok() { echo "PASS  $1"; echo "PASS  $1" >> "$LOG"; }
ko() { echo "FAIL  $1"; echo "FAIL  $1" >> "$LOG"; FAIL=1; }
check() { if eval "$2"; then ok "$1"; else ko "$1"; return 1; fi; }
gradle() { "$P/gradlew" -p "$P" --project-cache-dir "$OUT/.gradle" -Pkotlin.project.persistent.dir="$OUT/.kotlin" --console=plain "$@"; }

# UI helpers (uiautomator dump of Compose test tags exposed as resource ids).
dump() { # retried: a dump taken while the screen is still changing can fail
  rm -f "$TMP/ui.xml"
  for _ in 1 2 3 4 5; do
    adb shell uiautomator dump /sdcard/mp-ui.xml 2>&1 | grep -q dumped && adb pull /sdcard/mp-ui.xml "$TMP/ui.xml" >/dev/null 2>&1 && return 0
    sleep 1
  done
  echo '<hierarchy/>' > "$TMP/ui.xml"
}
node() { # node <resource-id> <field: center|text|all-text>
  python3 -I - "$TMP/ui.xml" "$1" "$2" <<'PY'
import sys, re, xml.etree.ElementTree as ET
root = ET.parse(sys.argv[1]).getroot(); rid, field = sys.argv[2], sys.argv[3]
for n in root.iter('node'):
    if n.get('resource-id') == rid:
        if field == 'center':
            x1, y1, x2, y2 = map(int, re.findall(r'\d+', n.get('bounds'))); print((x1 + x2) // 2, (y1 + y2) // 2)
        else:
            parts = [m.get('text') or m.get('content-desc') or '' for m in n.iter('node')]
            print(' '.join(p for p in parts if p))
        break
PY
}
tap() { for _ in 1 2 3 4 5; do dump; C="$(node "$1" center)"; [ -n "$C" ] && { adb shell input tap $C; sleep 1; return 0; }; sleep 1; done; }
close_keyboard() { # Back hides the keyboard; wait until it is really gone (max 5 s)
  adb shell dumpsys input_method | grep -q 'mInputShown=true' || return 0
  adb shell input keyevent KEYCODE_BACK
  for _ in 1 2 3 4 5 6 7 8 9 10; do adb shell dumpsys input_method | grep -q 'mInputShown=true' || return 0; sleep 0.5; done
  echo "keyboard did not close"; return 1
}
wait_node() { # wait until a screen element is really shown (max 10 s); cold starts after a reinstall are slow
  for _ in 1 2 3 4 5 6 7 8 9 10; do dump; [ -n "$(node "$1" center)" ] && return 0; sleep 1; done; return 1
}
pid() { adb shell pidof "$PKG" | tr -d '\r'; }
launcher_start() { adb shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1; sleep 3; }
shot() { adb exec-out screencap -p > "$EVID/$1.png"; }

adb get-state >/dev/null 2>&1 || { echo "No emulator. Run: sh scripts/android-app.sh emulator"; exit 2; }

# Input readiness (TASK 011-E). sys.boot_completed=1 comes before the system can take keyboard input: on a cold boot
# the default keyboard (LatinIME) was bound only ~6 s later, and under host load System UI hit an ANR whose
# "isn't responding" dialog then held the focus — no keyboard, adb text went to the dialog, and every following
# check failed. Wait (max 120 s) until the IME is bound and nothing but a normal window has the focus; if an ANR
# dialog is up, stop here and say so: it is an emulator problem, not an app result, and is never clicked away.
ime_bound() {
  d="$(adb shell dumpsys input_method 2>/dev/null)"; def="$(adb shell settings get secure default_input_method | tr -d '\r')"
  echo "$d" | grep -q 'mBoundToMethod=true' && echo "$d" | grep -qF "mCurId=$def" && [ -n "$def" ] && [ "$def" != null ]
}
focus_win() { adb shell dumpsys window 2>/dev/null | grep -m1 'mCurrentFocus=' | tr -d '\r'; }
input_ready() {
  t=0
  while :; do
    if [ "$(adb shell getprop sys.boot_completed | tr -d '\r')" = 1 ] && ime_bound && ! focus_win | grep -qiE 'Not Responding|isn.t responding'; then
      echo "  input ready after ${t} s of waiting" | tee -a "$LOG"; return 0
    fi
    [ $t -ge 120 ] && return 1
    sleep 1; t=$((t + 1))
  done
}
echo "== 0. Emulator input readiness"
if ! check "emulator ready for input: boot completed, default keyboard bound, no ANR dialog in focus (max 120 s)" input_ready; then
  echo "  focus: $(focus_win | sed 's/.*mCurrentFocus=//')" | tee -a "$LOG"
  echo "  IME bound: $(ime_bound && echo yes || echo no)" | tee -a "$LOG"
  echo "Emulator not ready (see above); nothing else was run. Restart it: adb emu kill; sh scripts/android-app.sh emulator"
  exit 1
fi

# The PO's own settings (address, station, language) must survive this run: the UI tests reset them and
# uninstall the app. Back them up (private temp file, never printed) and restore them at the end (hash checked).
PREFS=shared_prefs/metro-pocket-settings.xml
BACKUP=""
if adb shell run-as "$PKG" cat "$PREFS" > "$TMP/prefs.xml" 2>/dev/null && grep -q '<map' "$TMP/prefs.xml"; then
  chmod 600 "$TMP/prefs.xml"; BACKUP="$TMP/prefs.xml"; echo "existing app settings backed up (restored at the end)"
fi
restore_prefs() {
  [ -n "$BACKUP" ] || return 0
  adb shell am force-stop "$PKG"
  # Not "adb exec-in run-as … cat >": that silently left the file unchanged (TASK 008-D). Push to a temp file,
  # copy it in as the app user, delete the temp file at once.
  adb push "$BACKUP" /data/local/tmp/mp-prefs.xml >/dev/null && adb shell chmod 644 /data/local/tmp/mp-prefs.xml
  adb shell "run-as $PKG cp /data/local/tmp/mp-prefs.xml $PREFS"
  adb shell rm -f /data/local/tmp/mp-prefs.xml
  check "existing app settings restored unchanged (sha-256 match)" "[ \"\$(adb shell run-as $PKG cat $PREFS | shasum -a 256)\" = \"\$(shasum -a 256 < '$BACKUP')\" ]"
}

echo "== 1. core JVM unit tests + debug APK"
gradle :core:test :app:assembleDebug > "$TMP/build.log" 2>&1
check "gradle :core:test :app:assembleDebug exit code 0" "[ $? -eq 0 ]"
python3 -I - "$OUT/core/test-results/test" > "$TMP/core.txt" <<'PY'
import glob, sys, xml.etree.ElementTree as ET
t = f = e = s = 0
for x in glob.glob(sys.argv[1] + "/*.xml"):
    r = ET.parse(x).getroot(); t += int(r.get('tests')); f += int(r.get('failures')); e += int(r.get('errors')); s += int(r.get('skipped'))
print(t, f, e, s)
PY
read CT CF CE CS < "$TMP/core.txt"
check "core tests: $CT run, $CF failures, $CE errors, $CS skipped" "[ $CT -gt 60 ] && [ $CF -eq 0 ] && [ $CE -eq 0 ]"

echo "== 2. APK content"
AAPT="$ANDROID_HOME/build-tools/36.0.0/aapt2"
"$AAPT" dump permissions "$APK" > "$TMP/perm.txt" 2>&1
check "no INTERNET permission in the APK" "! grep -q 'android.permission.INTERNET' '$TMP/perm.txt'"
"$AAPT" dump badging "$APK" > "$TMP/badging.txt" 2>&1
check "package $PKG, targetSdk 36, minSdk 26" "grep -q \"name='$PKG'\" '$TMP/badging.txt' && grep -q \"targetSdkVersion:'36'\" '$TMP/badging.txt' && grep -q \"minSdkVersion:'26'\" '$TMP/badging.txt'"
check "launcher label is Métro Pocket" "grep -q \"application-label:'Métro Pocket'\" '$TMP/badging.txt'"
SAME=1
for f in "$ROOT"/shared/test-fixtures/*.json; do unzip -p "$APK" "assets/fixtures/$(basename "$f")" | cmp -s - "$f" || SAME=0; done
unzip -p "$APK" assets/translations/strings.json | cmp -s - "$ROOT/shared/translations/strings.json" || SAME=0
unzip -p "$APK" assets/tokens/tokens.json | cmp -s - "$ROOT/shared/design-tokens/tokens.json" || SAME=0
for f in "$ROOT"/design/assets/fonts/*.ttf "$ROOT"/design/assets/fonts/OFL-*.txt; do unzip -p "$APK" "assets/fonts/$(basename "$f")" | cmp -s - "$f" || SAME=0; done
check "bundled fixtures (10), strings, tokens, fonts + OFL are byte-identical to shared/ and design/" "[ $SAME -eq 1 ] && [ \$(unzip -l '$APK' | grep -c 'assets/fixtures/') -eq 10 ]"

echo "== 3. Compose UI tests on the emulator (instrumentation)"
IME0="$(adb shell settings get secure show_ime_with_hard_keyboard | tr -d '\r')"
adb shell settings put secure show_ime_with_hard_keyboard 1   # temporary: show the on-screen keyboard (AVD has a hw keyboard)
gradle :app:connectedDebugAndroidTest > "$TMP/ui.log" 2>&1
UICODE=$?
cp "$TMP/ui.log" "$METRO_POCKET_ANDROID_BUILD/ui-test-gradle.log"   # kept for CI artifacts / review (no personal data)
adb shell settings put secure show_ime_with_hard_keyboard "$IME0"
check "emulator setting show_ime_with_hard_keyboard restored to $IME0" "[ \"\$(adb shell settings get secure show_ime_with_hard_keyboard | tr -d '\r')\" = '$IME0' ]"
check "gradle :app:connectedDebugAndroidTest exit code 0" "[ $UICODE -eq 0 ]"
python3 -I - "$OUT/app/outputs/androidTest-results/connected" > "$TMP/uit.txt" <<'PY'
import glob, sys, xml.etree.ElementTree as ET
t = f = e = s = 0
for x in glob.glob(sys.argv[1] + "/**/*.xml", recursive=True):
    for r in ET.parse(x).getroot().iter('testsuite'):  # root is <testsuites>
        t += int(r.get('tests')); f += int(r.get('failures')); e += int(r.get('errors')); s += int(r.get('skipped'))
print(t, f, e, s)
PY
read UT UF UE US < "$TMP/uit.txt"
check "UI tests: $UT run, $UF failures, $UE errors, $US skipped" "[ $UT -ge 8 ] && [ $UF -eq 0 ] && [ $UE -eq 0 ] && [ $US -eq 0 ]"
check "test APK not left installed" "! adb shell pm list packages | grep -q '$PKG.test'"
grep -E "FAILED|AssertionError" "$TMP/ui.log" | head -20 | tee -a "$LOG"   # also in the CI job log (TASK 015-H)

echo "== 4. Real app: install, launcher start, process kill, background"
adb install -r "$APK" > /dev/null
check "exactly one launcher entry for $PKG" "[ \$(adb shell cmd package query-activities --brief -a android.intent.action.MAIN -c android.intent.category.LAUNCHER | grep -c '$PKG/') -eq 1 ]"
adb logcat -c
adb shell am start -W -n "$PKG/.MainActivity" --ez reset true --es lang fr --es screen settings --ez pause true > /dev/null; sleep 3
tap settings-address
adb shell input text "12%srue%sExemple%s94300%sVincennes"      # fictional address (adb input: %s = space)
typed() { for _ in 1 2 3 4 5 6 7 8 9 10; do dump; node settings-address all-text | grep -q '12 rue Exemple 94300 Vincennes' && return 0; sleep 1; done; return 1; }
# adb text injection itself can lose key events on a loaded CI emulator (PR #52 run 49540059774). That is the test
# tool, not the app: only then is the field cleared and the text typed once more. The check below is unchanged.
if ! typed; then
  echo "  field after 10 s: '$(node settings-address all-text)' — adb input incomplete, typing once more" | tee -a "$LOG"
  tap settings-address; adb shell input keyevent KEYCODE_MOVE_END
  for _ in $(seq 40); do adb shell input keyevent KEYCODE_DEL; done
  adb shell input text "12%srue%sExemple%s94300%sVincennes"
  typed || echo "  field after the second try: '$(node settings-address all-text)'" | tee -a "$LOG"
fi
check "typed text fully arrived in the field before closing the keyboard" "node settings-address all-text | grep -q '12 rue Exemple 94300 Vincennes'"
close_keyboard                                                   # like the user: Back (ESC does not close the on-screen keyboard)
tap settings-save
dump; check "address saved (status shows Enregistré)" "node settings-status all-text | grep -q 'Enregistré'"
P0="$(pid)"
for i in 1 2 3 4 5; do
  adb shell input keyevent KEYCODE_HOME; sleep 2
  launcher_start
  check "home + launcher re-entry $i: same process, app in front" "[ \"\$(pid)\" = '$P0' ] && adb shell dumpsys activity activities | grep -q 'topResumedActivity.*$PKG'"
done
for i in 1 2 3 4 5; do
  adb shell am force-stop "$PKG"; sleep 1
  check "force-stop $i: process gone" "[ -z \"\$(pid)\" ]"
  launcher_start
  tap gear; wait_node settings-address
  check "relaunch $i: new process, saved address still there" "[ -n \"\$(pid)\" ] && node settings-address all-text | grep -q '12 rue Exemple 94300 Vincennes'" \
    || { echo "  diag (fictional test data only): field=[$(node settings-address all-text)] pid=[$(pid)]" >> "$LOG"; adb exec-out screencap -p > "$METRO_POCKET_ANDROID_BUILD/diag-relaunch-$i.png"; }
done
dump; check "language FR kept after relaunch" "node tab-home all-text | grep -q 'Accueil'"

echo "== 4b. Back key"
IME1="$(adb shell settings get secure show_ime_with_hard_keyboard | tr -d '\r')"
adb shell settings put secure show_ime_with_hard_keyboard 1; sleep 1
adb shell am force-stop "$PKG"; launcher_start; tap gear; tap settings-address; sleep 2
check "tapping the address field opens the on-screen keyboard" "adb shell dumpsys input_method | grep -q 'mInputShown=true'"
adb shell input keyevent KEYCODE_BACK; sleep 2
dump; check "Back #1 closes the keyboard and stays on Settings" "adb shell dumpsys input_method | grep -q 'mInputShown=false' && [ -n \"\$(node settings-address center)\" ] && [ -n \"\$(node tabs center)\" ]"
adb shell input keyevent KEYCODE_BACK; sleep 2
dump; check "Back #2 on Settings returns to Home" "[ -n \"\$(node countdown center)\" ]"
adb shell input keyevent KEYCODE_BACK; sleep 2
check "Back #3 on Home leaves the app (launcher in front), no crash" "! adb shell dumpsys activity activities | grep -q 'topResumedActivity.*$PKG' && ! adb logcat -d -b crash | grep -q '$PKG'"
adb shell settings put secure show_ime_with_hard_keyboard "$IME1"

echo "== 5. Running DEMO clock and animations"
adb shell am start -W -n "$PKG/.MainActivity" --es scenario READY --es screen home > /dev/null; sleep 3
dump; C0="$(node countdown all-text)"; T0="$(node demo-clock all-text)"
sleep 61   # the DEMO clock started with the app: after 61 s it has moved at least one whole minute
dump; C1="$(node countdown all-text)"; T1="$(node demo-clock all-text)"
echo "countdown '$C0' @$T0 → '$C1' @$T1" >> "$LOG"
N0=$(echo "$C0" | grep -o '^[0-9]*'); N1=$(echo "$C1" | grep -o '^[0-9]*')
check "countdown runs in real time ($C0 → $C1, clock $T0 → $T1)" "[ -n '$N0' ] && [ -n '$N1' ] && [ \$(( $N0 - $N1 )) -ge 1 ] && [ '$T0' != '$T1' ]"
adb exec-out screencap -p > "$TMP/f1.png"; sleep 0.45; adb exec-out screencap -p > "$TMP/f2.png"
check "Mochi / train animation: two frames 0.45 s apart differ" "! cmp -s '$TMP/f1.png' '$TMP/f2.png'"

echo "== 6. Screenshots (FR / EN, every screen, every Mochi state)"
for lang in fr en; do
  for s in home route settings; do
    adb shell am start -W -n "$PKG/.MainActivity" --es lang $lang --es screen $s --ez pause true --es scenario READY > /dev/null; sleep 3
    shot "$s-$lang"
  done
done
for st in IDLE READY RUN DEADLINE_PASSED MISSED UNKNOWN; do
  adb shell am start -W -n "$PKG/.MainActivity" --es lang fr --es screen home --ez pause true --es scenario $st > /dev/null; sleep 3
  shot "state-$st"
done
adb shell settings put secure show_ime_with_hard_keyboard 1; sleep 2   # before the app takes focus
adb shell am force-stop "$PKG"
adb shell am start -W -n "$PKG/.MainActivity" --es lang fr --es screen settings --ez pause true > /dev/null; sleep 3
tap settings-address; sleep 3; shot settings-keyboard-fr
check "on-screen keyboard visible in the keyboard screenshot" "adb shell dumpsys input_method | grep -q 'mIsInputViewShown=true'"
close_keyboard
adb shell settings put secure show_ime_with_hard_keyboard "$IME0"
FS0="$(adb shell settings get system font_scale | tr -d '\r')"
adb shell settings put system font_scale 1.3; sleep 2
adb shell am start -W -n "$PKG/.MainActivity" --es lang fr --es screen home --ez pause true > /dev/null; sleep 3; shot home-fr-font130
adb shell settings put system font_scale "$FS0"
check "temporary emulator settings restored (font_scale $FS0, keyboard $IME0)" "[ \"\$(adb shell settings get system font_scale | tr -d '\r')\" = '$FS0' ] && [ \"\$(adb shell settings get secure show_ime_with_hard_keyboard | tr -d '\r')\" = '$IME0' ]"

echo "== 7. Crash log"
adb logcat -d -b crash > "$TMP/crash.txt"
check "no crash in the crash buffer since install" "! grep -q '$PKG' '$TMP/crash.txt'"

# Leave the app for the reviewer: test settings removed, the PO's own settings (if any) restored, Home, clock running.
adb shell am start -W -n "$PKG/.MainActivity" --ez reset true > /dev/null; sleep 2
restore_prefs
adb shell am start -W -n "$PKG/.MainActivity" > /dev/null
rm -rf "$TMP"
echo "log: $LOG"
if [ $FAIL -eq 0 ]; then echo "ANDROID TESTS: ALL PASSED"; exit 0; else echo "ANDROID TESTS: FAILED"; exit 1; fi
