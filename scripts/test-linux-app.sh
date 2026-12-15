#!/bin/sh
# Métro Pocket Linux MVP checks (TASK 009-C). Exit 0 only if every check passed.
#   sh scripts/test-linux-app.sh            # everything (about 4 min); leaves the app running for VNC review
#   MP_SHOTS_ONLY=1 sh scripts/test-linux-app.sh   # only the evidence screenshots
# The app runs in the Docker Ubuntu 24.04 container (real GTK 4 on X11). Clicks and keys are real X events
# (xdotool), positions come from the app's test log (MP_TEST_LOG: screen, layout, Mochi state, widget bounds —
# never the address). Tests use their own settings file, so the review settings are never touched, and type only
# a fictional address.
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
ENV="$ROOT/scripts/linux-env.sh"
NAME=metro-pocket-linux
EVID="$ROOT/docs/evidence/linux"
LOG="${METRO_POCKET_LINUX_STATE:-$HOME/Library/Caches/metro-pocket/linux}/test-linux-app.log"
APP=/work/app/metro-pocket
TLOG=/tmp/metro-pocket/mvp-test.log
TSET=/tmp/metro-pocket/test-settings.ini
FAKE_ADDR="8 rue de l'Exemple, 94300 Vincennes"   # fictional test address
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT INT TERM
FAIL=0; PASS=0
mkdir -p "$EVID" "$(dirname "$LOG")"; : > "$LOG"
ok() { echo "PASS  $1" | tee -a "$LOG"; PASS=$((PASS + 1)); }
ko() { echo "FAIL  $1" | tee -a "$LOG"; FAIL=$((FAIL + 1)); }
check() { if eval "$2"; then ok "$1"; else ko "$1"; return 1; fi; }
inside() { docker exec "$NAME" "$@"; }
note() { echo "  $*" | tee -a "$LOG"; }

# ---- app control
stop() {
  inside pkill -x metro-pocket >/dev/null 2>&1 || return 0
  i=0; while inside pgrep -x metro-pocket >/dev/null 2>&1; do i=$((i + 1)); [ $i -gt 20 ] && return 1; sleep 0.5; done
}
# launch [options…]: test settings file + test log; waits for the first laid-out screen.
fresh_log() { inside sh -c ": > $TLOG"; }   # empty (not delete) the test log so no old line is read
launch() {
  stop; fresh_log
  # LAUNCH_ENV="NAME=value …": extra environment for this launch only (e.g. the fake PRIM key check)
  # shellcheck disable=SC2086
  docker exec -d -e MP_TEST_LOG=$TLOG $(for v in ${LAUNCH_ENV:-}; do printf -- '-e %s ' "$v"; done) "$NAME" dbus-run-session -- sh -c 'exec "$0" "$@" >/tmp/metro-pocket/mvp.log 2>&1' \
    "$APP" --settings=$TSET "$@"
  # the app empties the test log at start; wait for this run's ready line and its widget list
  i=0; until inside sh -c "grep -q '^ready=1' $TLOG && grep -q '^widgets=end' $TLOG" 2>/dev/null; do
    i=$((i + 1)); [ $i -gt 60 ] && return 1; sleep 0.5; done
}
state() { inside sh -c "grep '^state=' $TLOG | tail -1"; }
# wait_state <grep pattern> [seconds]: until the last state line matches AND the screen has been drawn — the app
# writes the widget list only after a painted frame, so a list after the last state line means the user can see it.
# Clicking before that (e.g. under Valgrind, where drawing a screen takes ~20 s) would click a screen not yet shown.
drawn() { inside cat $TLOG | awk '/^state=/{s=NR} /^widgets=end/{w=NR} END{exit !(w>s)}'; }
wait_state() {
  lim=$(( ${2:-10} * 2 )); i=0
  until state | grep -q -- "$1"; do i=$((i + 1)); [ $i -gt $lim ] && return 1; sleep 0.5; done
  until drawn; do i=$((i + 1)); [ $i -gt $lim ] && return 1; sleep 0.5; done
}
# Bounds from the last widget list: "x,y,w,h" (window = whole screen at 0,0, there is no window manager).
raw_bounds() { # "x,y,w,h,s" — s = 1 inside the scrolled content, 0 for the fixed top bar / bottom tabs
  inside cat $TLOG | awk -v n="$1" '/^widgets=begin/{delete b} /^w=/{s=substr($0,3); k=s; sub(/=.*/,"",k); v=s; sub(/^[^=]*=/,"",v); b[k]=v} END{if(n in b) print b[n]}'
}
bounds() { raw_bounds "$1" | cut -d, -f1-4; }
in_scroller() { [ "$(raw_bounds "$1" | cut -d, -f5)" = 1 ]; }
has() { [ -n "$(bounds "$1")" ]; }
click() { # click <widget name>: move first (GTK on a bare X server ignores a click before any pointer motion)
  # Widgets below the visible part of the scrolled content: scroll with the mouse wheel (the app logs new positions).
  # The top bar and the bottom tabs are outside the scrolled content and are always visible: never scroll for them.
  n=0
  while :; do
    c=$(bounds "$1" | awk -F, '{print int($1+$3/2), int($2+$4/2)}')
    [ -n "$c" ] || { note "no widget $1"; return 1; }
    in_scroller "$1" || break
    top=$(bounds content | cut -d, -f2)
    bottom=$(bounds content | awk -F, '{print $2+$4}')
    y=${c#* }
    # wheel down (button 5) when below the visible part, wheel up (button 4) when above it (the app keeps the
    # scroll position when a screen is rebuilt, so a widget can be above the top after a click)
    if [ "$y" -ge $((bottom - 20)) ]; then wheel=5; elif [ "$y" -le $((top + 20)) ]; then wheel=4; else break; fi
    n=$((n + 1)); [ $n -gt 8 ] && { note "cannot scroll to $1"; return 1; }
    inside xdotool mousemove 500 $((top + 100)) click --repeat 5 $wheel; sleep 1
  done
  # Press only when the app is ready for it: its test log says the pointer is over the target (hover line written
  # after this move, naming the widget). Pressing earlier raced GTK's pointer-focus update after a rebuilt top bar:
  # the press reached the old state, GTK cancelled the click on the release, and the click was lost (TASK 011-E).
  n0=$(inside sh -c "wc -l < $TLOG")
  inside xdotool mousemove 1 1 sleep 0.1 mousemove $c
  i=0; until inside sh -c "tail -n +$((n0 + 1)) $TLOG | grep '^hover=' | tail -1 | grep -qF '|$1|'"; do
    i=$((i + 1)); [ $i -gt 20 ] && { note "the app did not report the pointer over $1"; return 1; }; sleep 0.25; done
  inside xdotool mousedown 1 sleep 0.05 mouseup 1   # a real click lasts tens of ms, not the 1 ms of "click"
}
wid() { inside xdotool search --name '^Métro Pocket$' | head -1; }
shot() { # shot <file>: the app window only
  w=$(wid); [ -n "$w" ] || return 1
  inside xwd -id "$w" -silent -display :1 | python3 "$ROOT/scripts/xwd2png.py" > "$1"
}
# burst <n> <prefix>: n captures of the window ~0.1 s apart in ONE container command (a single screenshot through
# docker exec + PNG conversion takes ~0.85 s, close to the 0.9 s Mochi cycle: sampled like that every image can land
# on the same frame). Writes <prefix>1.png … and prints the capture times (seconds) for the timing checks.
burst() {
  w=$(wid); [ -n "$w" ] || return 1
  inside sh -c "for k in \$(seq 1 $1); do date +%s.%N; xwd -id $w -silent -display :1 > /tmp/metro-pocket/burst\$k.xwd; sleep 0.1; done"
  for k in $(seq 1 "$1"); do inside cat /tmp/metro-pocket/burst$k.xwd | python3 "$ROOT/scripts/xwd2png.py" > "$2$k.png"; done
}
crop_same() { [ "$(distinct "$3" "$1" "$2")" = 1 ]; } # crop_same a.png b.png x,y,w,h → region identical
distinct() { # distinct x,y,w,h f1.png f2.png … → number of different images of that region
  python3 - "$@" <<'PY'
import sys, zlib, struct
def load(p):
    d = open(p, 'rb').read(); pos = 8; w = h = 0; idat = b''
    while pos < len(d):
        n, t = struct.unpack('>I4s', d[pos:pos + 8]); c = d[pos + 8:pos + 8 + n]
        if t == b'IHDR': w, h = struct.unpack('>II', c[:8])
        if t == b'IDAT': idat += c
        pos += 12 + n
    raw = zlib.decompress(idat); bpp = (len(raw) // h - 1) // w; rows = []; prev = bytearray(w * bpp); stride = w * bpp
    for y in range(h):
        f = raw[y * (stride + 1)]; line = bytearray(raw[y * (stride + 1) + 1:(y + 1) * (stride + 1)])
        for i in range(stride):
            a = line[i - bpp] if i >= bpp else 0; b = prev[i]; c = prev[i - bpp] if i >= bpp else 0
            if f == 1: line[i] = (line[i] + a) & 255
            elif f == 2: line[i] = (line[i] + b) & 255
            elif f == 3: line[i] = (line[i] + (a + b) // 2) & 255
            elif f == 4:
                p = a + b - c; pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
                line[i] = (line[i] + (a if pa <= pb and pa <= pc else b if pb <= pc else c)) & 255
        rows.append(bytes(line)); prev = line
    return rows, bpp
x, y, w, h = map(int, sys.argv[1].split(','))
seen = set()
for f in sys.argv[2:]:
    rows, bpp = load(f)
    seen.add(b''.join(rows[j][x * bpp:(x + w) * bpp] for j in range(y, y + h)))
print(len(seen))
PY
}
no_errors() { ! inside grep -qiE 'ERROR|CRITICAL|WARNING|segfault' /tmp/metro-pocket/mvp.log; }

screenshots() {
  echo "== Screenshots (docs/evidence/linux): FR/EN × Home/Route/Settings, narrow 400 px, regular 1000 px, wide 1280 px"
  for lang in fr en; do
    for size in 1000x720 400x800 1280x800; do
      case $size in 1000x720) lay=regular ;; 400x800) lay=narrow ;; *) lay=wide ;; esac
      for scr in home route settings; do
        [ $lay = wide ] && [ $scr != home ] && continue
        launch --reset --scenario=READY --pause --no-animation --lang=$lang --size=$size --screen=$scr || { ko "launch $lang $size $scr"; continue; }
        f="$EVID/mvp-$lay-$scr-$lang.png"
        check "screenshot $lay $scr $lang" "wait_state 'screen=$scr layout=$lay lang=$lang' && shot '$f' && [ -s '$f' ]"
      done
    done
  done
  for sc in RUN MISSED UNKNOWN after-midnight; do
    launch --reset --scenario=$sc --pause --no-animation --lang=fr --size=1000x720 || { ko "launch $sc"; continue; }
    check "screenshot scenario $sc" "wait_state 'scenario=$sc' && shot '$EVID/mvp-regular-home-$sc-fr.png'"
  done
}

if [ "${MP_SHOTS_ONLY:-0}" = 1 ]; then
  screenshots; launch --reset >/dev/null 2>&1; stop
  sh "$ENV" restart-app > /dev/null 2>&1
  echo "$PASS passed, $FAIL failed"; [ $FAIL -eq 0 ]; exit $?
fi

echo "== 1. Cold and warm start (linux-env.sh run builds apps/linux in the container and opens the window)"
sh "$ENV" down >/dev/null 2>&1
sh "$ENV" run > "$TMP/run.txt" 2>&1
check "cold start: linux-env.sh run exit 0" "[ $? -eq 0 ]"
grep -E "^OK|ERROR" "$TMP/run.txt" | tee -a "$LOG"
sh "$ENV" run > "$TMP/run2.txt" 2>&1
check "warm start: linux-env.sh run exit 0" "[ $? -eq 0 ]"
grep -E "^OK|ERROR" "$TMP/run2.txt" | tee -a "$LOG"
check "the app binary is a Linux x86-64 ELF linked to GTK 4" "inside readelf -h $APP | grep -q 'Machine:.*X86-64' && inside sh -c 'ldd $APP' | grep -q libgtk-4"
check "shared data copied into the build (10 fixtures, strings, tokens, 2 fonts + OFL)" \
  "[ \$(inside sh -c 'ls /work/app/share/metro-pocket/fixtures/*.json | wc -l') -eq 10 ] && inside test -s /work/app/share/metro-pocket/translations/strings.json && inside test -s /work/app/share/metro-pocket/fonts/OFL-PixelifySans.txt"

echo "== 2. Core tests (ctest: every shared fixture, rules, time zone, JSON, settings, sprite), sanitizers, Valgrind"
inside sh -c 'cd /work/app && ctest --output-on-failure' > "$TMP/ctest.txt" 2>&1
check "ctest exit 0, 100% passed (3 runs: Paris, New York, Seoul process time zone)" "[ $? -eq 0 ] && grep -q '100% tests passed' '$TMP/ctest.txt'"
inside /work/app/test-core --tap > "$TMP/tap.txt" 2>&1
note "core tests: $(grep -c '^ok' "$TMP/tap.txt") ok, $(grep -c '^not ok' "$TMP/tap.txt") not ok; $(grep 'checkpoints checked' "$TMP/tap.txt" | sed 's/^# //')"
inside sh -c 'cmake -S /src/linux -B /work/app-asan -G Ninja -DCMAKE_BUILD_TYPE=Debug -DMP_SANITIZE=ON -DMP_SHARED_DIR=/src/shared -DMP_FONTS_DIR=/src/fonts -DMP_GOLDEN_FILE=/src/golden/mochi-v2-cells.json >/dev/null && ninja -C /work/app-asan >/dev/null' > "$TMP/asan-build.txt" 2>&1
check "ASan + UBSan build (core, tests and app)" "[ $? -eq 0 ]"
inside sh -c 'ASAN_OPTIONS=detect_leaks=1 UBSAN_OPTIONS=halt_on_error=1:print_stacktrace=1 /work/app-asan/test-core' > "$TMP/asan.txt" 2>&1
A=$?
if [ $A -ne 0 ] && grep -q "LeakSanitizer does not work under ptrace\|LeakSanitizer has encountered a fatal error" "$TMP/asan.txt"; then
  note "LeakSanitizer could not run here; leaks are checked by Valgrind below"
  inside sh -c 'ASAN_OPTIONS=detect_leaks=0 UBSAN_OPTIONS=halt_on_error=1:print_stacktrace=1 /work/app-asan/test-core' > "$TMP/asan.txt" 2>&1; A=$?
else
  note "LeakSanitizer ran (detect_leaks=1)"
fi
check "core tests under ASan + UBSan + LeakSanitizer: no error, no leak" "[ $A -eq 0 ] && ! grep -qE 'runtime error|AddressSanitizer|LeakSanitizer: detected' '$TMP/asan.txt'"
inside sh -c 'valgrind --error-exitcode=9 --leak-check=full --errors-for-leak-kinds=definite --quiet /work/app/test-core' > "$TMP/vg.txt" 2>&1
check "core tests under Valgrind memcheck: no error, no definite leak" "[ $? -eq 0 ]"
inside sh /src/linux/tests/sweep-negative.sh /src/linux /src/shared /src/fonts /src/golden/mochi-v2-cells.json > "$TMP/neg.txt" 2>&1
check "negative check: corrupted sweep reference (isolated copy) fails the C sweep test at line 100, pristine copy passes" "[ $? -eq 0 ] && grep -q 'SWEEP NEGATIVE CHECK: OK' '$TMP/neg.txt'"

echo "== 3. Failure messages and exit codes"
inside $APP --bogus > "$TMP/e1.txt" 2>&1; E=$?
check "unknown option → exit 2 and 'ERROR: unknown option'" "[ $E -eq 2 ] && grep -q '^ERROR: unknown option' '$TMP/e1.txt'"
inside $APP --scenario=nope > "$TMP/e2.txt" 2>&1; E=$?
check "unknown DEMO scenario → exit 2 and 'ERROR:'" "[ $E -eq 2 ] && grep -q '^ERROR: unknown DEMO scenario' '$TMP/e2.txt'"
inside $APP --data-dir=/nonexistent > "$TMP/e3.txt" 2>&1; E=$?
check "missing data folder → exit 1 and 'ERROR: data folder not found'" "[ $E -eq 1 ] && grep -q '^ERROR: data folder not found' '$TMP/e3.txt'"
inside $APP --data-dir=/src/shared > "$TMP/e4.txt" 2>&1; E=$?
check "data folder without the build copy (no fonts) → exit 1 and 'ERROR:'" "[ $E -eq 1 ] && grep -q '^ERROR:' '$TMP/e4.txt'"
inside $APP --help > "$TMP/h.txt" 2>&1
check "--help lists the 14 DEMO scenarios" "[ \$(sed -n 's/^DEMO scenarios://p' '$TMP/h.txt' | wc -w) -eq 14 ]"

echo "== 4. Home, screen switching (real clicks), FR/EN"
launch --reset --size=1000x720
check "window opens: Home, regular layout (1000 px), default scenario READY" "wait_state 'screen=home layout=regular' && state | grep -q 'scenario=READY mochi=READY'"
check "exactly one native X11 window titled 'Métro Pocket'" "[ \$(inside xdotool search --name '^Métro Pocket\$' | wc -l) -eq 1 ]"
check "Home shows LCD, Mochi, countdown, Leave by, last ride card, next departure card, DEMO marks" \
  "has lcd-device && has mochi-READY && has countdown && has leave-by && has card-last-ride && has card-next && has lcd-demo && has demo-badge && has catch-badge && has track"
check "Home: +1 legend shown (route after midnight, now before midnight)" "has plus-one-note"
click tab-route
check "click 'Trajet' tab → Route screen" "wait_state 'screen=route'"
check "Route shows the summary, total duration and the timeline rows" "has route-summary && has route-duration && has route-timeline && has timeline-row && has next-day-note"
click tab-settings
check "click 'Réglages' tab → Settings screen" "wait_state 'screen=settings'"
check "Settings: address, disabled search + note, location switch + note, manual station, FR/EN, PRIM note, Save, DEMO tools" \
  "has settings-address && has settings-search && has settings-search-note && has settings-location && has location-note && has lang-fr && has lang-en && has prim-note && has settings-save && has demo-tools && has scenario-RUN"
click lang-en
check "click 'English' → whole UI in English" "wait_state 'screen=settings layout=regular lang=en'"
check "language saved right away (test settings file: language=en)" "inside grep -q '^language=en' $TSET"
click tab-home
check "click 'Home' tab → Home in English" "wait_state 'screen=home layout=regular lang=en'"
click see-route
check "click 'See route' button → Route" "wait_state 'screen=route'"
click tab-settings
check "click 'Settings' tab from Route → Settings screen (English)" "wait_state 'screen=settings layout=regular lang=en'"
click lang-fr
check "click 'Français' → back to French" "wait_state 'screen=settings layout=regular lang=fr'"
check "no GTK warning or error so far" "no_errors"

echo "== 5. Address save and relaunch (fictional address only)"
click settings-address; sleep 0.3
inside xdotool type --delay 30 "$FAKE_ADDR"
check "typing shows 'unsaved changes'" "i=0; until inside grep -q '^settings_status=unsaved' $TLOG; do i=\$((i+1)); [ \$i -gt 20 ] && break; sleep 0.3; done; inside grep -q '^settings_status=unsaved' $TLOG"
click settings-save
check "click Save → saved" "i=0; until inside grep -q '^save=ok' $TLOG; do i=\$((i+1)); [ \$i -gt 20 ] && break; sleep 0.3; done; inside grep -q '^save=ok' $TLOG"
check "settings file holds the typed fictional address, mode 0600" "inside grep -qF \"homeAddress=$FAKE_ADDR\" $TSET && [ \"\$(inside stat -c %a $TSET)\" = 600 ]"
check "location on by default → manual station field hidden" "! has settings-manual"
click settings-location; sleep 1
check "location switch off → manual station field appears" "inside grep -q '^use_location=0' $TLOG && has settings-manual"
# Clipboard inside the app (TASK 011-B): copy the address field (Ctrl+A, Ctrl+C), paste it into the manual station
# field (Ctrl+V), save; the settings file must hold the same fictional text twice. No clipboard tool is installed.
click settings-address; sleep 0.3
inside xdotool key ctrl+a ctrl+c; sleep 0.5
click settings-manual; sleep 0.3
inside xdotool key ctrl+a ctrl+v; sleep 0.5
click settings-save
check "clipboard: Ctrl+C in the address, Ctrl+V in the station field → saved station equals the fictional address" "i=0; until inside grep -qF \"manualStation=$FAKE_ADDR\" $TSET; do i=\$((i+1)); [ \$i -gt 20 ] && break; sleep 0.3; done; inside grep -qF \"manualStation=$FAKE_ADDR\" $TSET && inside grep -qF \"homeAddress=$FAKE_ADDR\" $TSET"
launch --size=1000x720 --screen=settings
check "relaunch: address restored (address_set=1, without logging the text)" "inside grep -q '^address_set=1' $TLOG"
check "relaunch: language restored (fr)" "wait_state 'lang=fr'"
click lang-en
check "click 'English' after relaunch → English (saved for the next launch)" "wait_state 'screen=settings layout=regular lang=en'"
launch --size=1000x720
check "relaunch after switching to English: English restored" "wait_state 'screen=home layout=regular lang=en'"
check "test log never contains the address" "! inside grep -qF 'Exemple' $TLOG"

echo "== 6. Countdown and animation"
launch --reset --scenario=READY --size=1000x720
C1=$(state | sed 's/.*countdown=\([^ ]*\).*/\1/')
note "countdown at start: $C1 min (READY 23:49 → leave by 00:07)"
R1=$(inside grep -c '^chrome=rebuilt' $TLOG)
check "countdown goes down by 1 within 61 s while the DEMO clock runs" "wait_state 'countdown=$((C1 - 1)) ' 61"
check "minute change: content updated but top bar / tabs not replaced (no lost click or focus)" \
  "[ \"\$(inside grep -c '^chrome=rebuilt' $TLOG)\" = '$R1' ]"
B=$(bounds mochi-READY)
# READY: 2 frames in a 0.9 s cycle (0.45 s each, same rule as Android). 12 captures, each gap shorter than one frame
# and the whole burst longer than one cycle (both checked from the real capture times), so both frames must
# appear — and only those two (no third image, no blank).
burst 12 "$TMP/m" > "$TMP/times.txt"
SPAN=$(awk 'NR==1{f=$1} {if (NR>1 && $1-p>g) g=$1-p; p=$1} END{printf "%.2f %.2f", p-f, g}' "$TMP/times.txt")
note "capture span, largest gap (s): $SPAN"
check "capture timing valid for the check: span > 0.9 s (one cycle), every gap < 0.45 s (one frame)" \
  "echo '$SPAN' | awk '{exit !(\$1 > 0.9 && \$2 < 0.45)}'"
N=$(distinct "$B" "$TMP"/m*.png)
check "Mochi animates: exactly 2 different frames in > 1 cycle (seen: $N)" "[ '$N' = 2 ]"
T=$(bounds track)
shot "$TMP/c.png"; sleep 1.1; shot "$TMP/d.png"
check "simulated train moves on the track (24 steps of 250 ms)" "! crop_same '$TMP/c.png' '$TMP/d.png' '$T'"
launch --scenario=READY --no-animation --size=1000x720
B=$(bounds mochi-READY)
shot "$TMP/e.png"; sleep 1; shot "$TMP/f.png"
check "--no-animation (same as system 'animations off'): Mochi stays on frame 1" "crop_same '$TMP/e.png' '$TMP/f.png' '$B'"
launch --scenario=READY --pause --size=1000x720
check "--pause: DEMO clock paused" "wait_state 'paused=1'"
click tab-settings
check "click 'Réglages' tab → Settings (DEMO tools)" "wait_state 'screen=settings'"
click demo-pause
check "DEMO tools: Resume → clock running" "wait_state 'paused=0'"
click scenario-RUN
check "DEMO tools: scenario RUN → Mochi RUN" "wait_state 'scenario=RUN mochi=RUN'"
click demo-restart
check "DEMO tools: Restart keeps the scenario" "wait_state 'scenario=RUN mochi=RUN'"

echo "== 7. All 14 DEMO scenarios open without error"
for sc in IDLE READY RUN DEADLINE_PASSED MISSED UNKNOWN; do
  launch --scenario=$sc --pause --size=1000x720
  check "scenario $sc → Mochi $sc" "wait_state 'scenario=$sc mochi=$sc ' && has mochi-$sc && no_errors"
done
for sc in after-midnight dst-spring dst-autumn transfer-fail no-route permission-denied api-error stale-data; do
  launch --scenario=$sc --pause --size=1000x720
  check "scenario $sc → opens, $(state | sed 's/.*\(mochi=[^ ]*\).*/\1/'), no error" "wait_state 'scenario=$sc' && no_errors"
done
launch --scenario=stale-data --pause --size=1000x720
check "stale-data: old-data note shown" "has stale-note"
launch --scenario=MISSED --pause --size=1000x720
check "MISSED: alert note shown, LCD column keeps its width (≤ 360 px, long note wraps)" \
  "has alert-note && [ \$(bounds lcd-device | cut -d, -f3) -le 360 ]"
launch --scenario=UNKNOWN --pause --size=1000x720
check "UNKNOWN: no countdown time, 'data unavailable' notes, no +1" "state | grep -q 'countdown=--' && has next-unknown && ! has plus-one-note"
click tab-route
check "UNKNOWN: Route shows 'cannot show the route'" "wait_state 'screen=route' && has route-unknown"

echo "== 4b. Accessibility: every control has an accessible name (GTK test a11y backend GTK_A11Y=test, not a screen reader)"
# a11y=<role>|<widget>|<1 named, 0 not> lines from the last painted widget list (testlog.c: audit)
a11y() { inside cat $TLOG | awk '/^widgets=begin/{delete r; n=0} /^a11y=/{r[++n]=substr($0,6)} END{for(i=1;i<=n;i++) print r[i]}'; }
for lang in fr en; do
  for scr in home route settings; do
    LAUNCH_ENV="GTK_A11Y=test" launch --reset --pause --size=1000x720 --lang=$lang --screen=$scr
    wait_state "screen=$scr layout=regular lang=$lang" >/dev/null || { ko "a11y $scr $lang: screen not shown"; continue; }
    a11y > "$TMP/a11y.txt"
    unnamed=$(grep -c '|0$' "$TMP/a11y.txt"); total=$(wc -l < "$TMP/a11y.txt" | tr -d ' ')
    check "a11y $scr $lang: $total controls (tabs, buttons, fields, switch), all named" \
      "[ $total -ge 3 ] && [ $unnamed -eq 0 ] && grep -q '^button|tab-home|1$' '$TMP/a11y.txt'" \
      || grep '|0$' "$TMP/a11y.txt" | sed 's/^/  unnamed: /' | tee -a "$LOG"
  done
done
check "a11y settings: address field, location switch and Save are in the audit" \
  "grep -q '|settings-address|1$' '$TMP/a11y.txt' && grep -q '^switch|settings-location|1$' '$TMP/a11y.txt' && grep -q '|settings-save|1$' '$TMP/a11y.txt'"

echo "== 7b. A PRIM key never reaches a log (random FAKE key, nothing is sent: no network code, PRIM on hold)"
FAKE_KEY="FAKE$(python3 -c 'import secrets; print(secrets.token_hex(14))')"
LAUNCH_ENV="PRIM_API_KEY=$FAKE_KEY" launch --reset --pause --size=1000x720
check "with a key set: PRIM provider chosen, not implemented → UNKNOWN, never a silent DEMO fallback" \
  "wait_state 'mochi=UNKNOWN' && inside grep -qx 'ERROR: notConfigured' /tmp/metro-pocket/mvp.log"
check "the fake key appears in no app output: stderr/stdout log, test log, settings file" \
  "! inside grep -rqF '$FAKE_KEY' /tmp/metro-pocket/mvp.log $TLOG $TSET"
LAUNCH_ENV="PRIM_API_KEY=$FAKE_KEY METRO_POCKET_DEMO=1" launch --reset --pause --size=1000x720
check "METRO_POCKET_DEMO=1 wins over a key: DEMO data (READY), key in no output" \
  "wait_state 'scenario=READY mochi=READY' && no_errors && ! inside grep -rqF '$FAKE_KEY' /tmp/metro-pocket/mvp.log $TLOG $TSET"
unset FAKE_KEY

echo "== 8. Window sizes (DESIGN.md breakpoints)"
launch --size=400x800
check "400 px → narrow: single column, bottom tabs, no top tabs" "wait_state 'layout=narrow' && has bottom-tabs && ! has top-tabs"
check "narrow: LCD above the cards (same x, card below)" "[ \$(bounds card-last-ride | cut -d, -f2) -gt \$(bounds lcd-device | cut -d, -f2) ]"
check "narrow: content fits the window width (no horizontal overflow)" "[ \$(bounds card-next | awk -F, '{print \$1+\$3}') -le 400 ]"
click tab-settings
check "narrow: bottom tab click → Settings" "wait_state 'screen=settings layout=narrow'"
launch --size=1000x720
check "1000 px → regular: LCD | cards, top tabs" "wait_state 'layout=regular' && has top-tabs && ! has bottom-tabs && [ \$(bounds card-last-ride | cut -d, -f1) -gt \$(bounds lcd-device | cut -d, -f1) ]"
launch --size=1280x800
check "1280 px → wide: cards in 2 columns + route strip" "wait_state 'layout=wide' && has route-strip && [ \$(bounds card-next | cut -d, -f1) -gt \$(bounds card-last-ride | cut -d, -f1) ]"
check "no GTK warning or error in any size" "no_errors"

echo "== 9. GUI app under ASan + UBSan, and Valgrind (clean exit with Ctrl+Q)"
stop; fresh_log
docker exec -d -e MP_TEST_LOG=$TLOG "$NAME" dbus-run-session -- sh -c 'ASAN_OPTIONS=detect_leaks=0 UBSAN_OPTIONS=halt_on_error=1:print_stacktrace=1 exec "$0" "$@" >/tmp/metro-pocket/mvp.log 2>&1' \
  /work/app-asan/metro-pocket --settings=$TSET --size=1000x720 --lang=fr
i=0; until inside sh -c "grep -q '^widgets=end' $TLOG" 2>/dev/null; do i=$((i + 1)); [ $i -gt 60 ] && break; sleep 0.5; done
# every step must take effect (checked in the app's state line), so the sanitizers really see these code paths
asan_steps() {
  click tab-route && wait_state 'screen=route' 20 &&
  click tab-settings && wait_state 'screen=settings' 20 &&
  click scenario-MISSED && wait_state 'scenario=MISSED mochi=MISSED' 20 &&
  click lang-en && wait_state 'screen=settings layout=regular lang=en' 20 &&
  click tab-home && wait_state 'screen=home layout=regular lang=en' 20 &&
  click tab-route && wait_state 'screen=route' 20 &&
  click tab-settings && wait_state 'screen=settings' 20 &&
  click lang-fr && wait_state 'screen=settings layout=regular lang=fr' 20
}
check "ASan app: every click took effect (Route, Settings, scenario MISSED, EN, Home, Route, Settings, FR)" asan_steps
inside xdotool key ctrl+q
i=0; while inside pgrep -f app-asan/metro-pocket >/dev/null 2>&1; do i=$((i + 1)); [ $i -gt 30 ] && break; sleep 0.5; done
check "ASan + UBSan app: screens, languages, scenario switched, Ctrl+Q exit, no error" \
  "inside grep -q '^exit=1' $TLOG && ! inside grep -qE 'runtime error|AddressSanitizer|ERROR' /tmp/metro-pocket/mvp.log"
note "app under ASan: LeakSanitizer off (GTK, fontconfig and Mesa keep caches until exit; leaks are checked on the core)"
fresh_log
# GSK_RENDERER=cairo: GTK's software renderer. The default OpenGL renderer runs Mesa's llvmpipe JIT, which is not our
# code and is far too slow under Valgrind; the ASan + UBSan run above uses the default renderer.
docker exec -d -e GSK_RENDERER=cairo -e MP_TEST_LOG=$TLOG "$NAME" dbus-run-session -- sh -c 'valgrind --error-exitcode=9 --leak-check=no --track-origins=no -q "$0" "$@" >/tmp/metro-pocket/mvp.log 2>&1; echo "vg_exit=$?" >> /tmp/metro-pocket/mvp-test.log' \
  $APP --settings=$TSET --size=1000x720 --no-animation
i=0; until inside sh -c "grep -q '^widgets=end' $TLOG" 2>/dev/null; do i=$((i + 1)); [ $i -gt 240 ] && break; sleep 0.5; done
vg_steps() {
  click tab-route && wait_state 'screen=route' 90 &&
  click tab-settings && wait_state 'screen=settings' 90 &&
  click tab-home && wait_state 'screen=home' 90
}
check "Valgrind app: every click took effect (Route, Settings, Home)" vg_steps
inside xdotool key ctrl+q
i=0; until inside sh -c "grep -q '^vg_exit=' $TLOG" 2>/dev/null; do i=$((i + 1)); [ $i -gt 120 ] && break; sleep 0.5; done
check "Valgrind memcheck on the GUI app (no invalid read/write, no uninitialised use): exit 0" \
  "[ \"\$(inside sh -c 'grep ^vg_exit= /tmp/metro-pocket/mvp-test.log | tail -1')\" = 'vg_exit=0' ]"
inside sh -c 'grep -c "==" /tmp/metro-pocket/mvp.log' > "$TMP/vgn.txt" 2>&1; note "valgrind report lines: $(cat "$TMP/vgn.txt")"

echo "== 10. Evidence screenshots"
screenshots

echo "== 11. Resources"
docker stats --no-stream --format '{{.MemUsage}} {{.CPUPerc}}' "$NAME" | sed 's/^/  container memory, CPU: /' | tee -a "$LOG"
note "app binary: $(inside sh -c "du -h $APP | cut -f1"), build folder: $(inside sh -c 'du -sh /work/app | cut -f1')"

echo "== 12. Leave the app running for VNC review (review settings, not the test file)"
stop
sh "$ENV" restart-app > "$TMP/final.txt" 2>&1
RC=$?; if [ "${GITHUB_ACTIONS:-}" = true ] || [ "${MP_NO_VNC:-0}" = 1 ]; then WHERE="headless Xvfb, no VNC"; else WHERE="vnc://localhost:5902"; fi
check "Métro Pocket left running for review ($WHERE)" "[ $RC -eq 0 ]"

echo "log: $LOG"
echo "$PASS passed, $FAIL failed"
if [ $FAIL -eq 0 ]; then echo "LINUX APP TESTS: ALL PASSED"; exit 0; else echo "LINUX APP TESTS: FAILED"; exit 1; fi
