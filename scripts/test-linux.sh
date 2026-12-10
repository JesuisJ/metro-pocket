#!/bin/sh
# Automated checks of the Linux GTK4 environment (TASK 009-B). Exit 0 only if every check passed.
#   sh scripts/test-linux.sh
# What the automation proves vs. what only the reviewer can prove:
#   - xdotool clicks and key presses go through the real X server to the real GTK4 app (same path as VNC input),
#   - but they are not the Mac keyboard + macOS Screen Sharing path; that one is checked by the reviewer.
# Only fictional text is typed. The app writes what it received to a test log only in this test (MP_SMOKE_LOG).
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
ENV="$ROOT/scripts/linux-env.sh"
NAME=metro-pocket-linux
EVID="$ROOT/docs/evidence/linux"
LOG="$HOME/Library/Caches/metro-pocket/linux/test-linux.log"
TLOG=/tmp/metro-pocket/smoke-test.log
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT INT TERM
FAIL=0
mkdir -p "$EVID" "$(dirname "$LOG")"; : > "$LOG"
ok() { echo "PASS  $1" | tee -a "$LOG"; }
ko() { echo "FAIL  $1" | tee -a "$LOG"; FAIL=1; }
check() { if eval "$2"; then ok "$1"; else ko "$1"; return 1; fi; }
inside() { docker exec "$NAME" "$@"; }
logval() { inside sh -c "grep '^$1=' $TLOG 2>/dev/null | tail -1 | cut -d= -f2-"; }
wait_log() { # wait_log key expected seconds
  t=0; while [ $t -lt $(( $3 * 2 )) ]; do [ "$(logval "$1")" = "$2" ] && return 0; sleep 0.5; t=$((t + 1)); done; return 1
}
shot() { inside xwd -root -silent -display :1 | python3 "$ROOT/scripts/xwd2png.py" > "$1"; }
center() { # center <key>: screen centre of a widget logged by the app
  python3 -c "import sys; x,y,w,h=map(int,sys.argv[1].split(',')); print(x+w//2, y+h//2)" "$(logval "$1")"
}

echo "== 1. Cold start (container stopped → app window)"
sh "$ENV" down >/dev/null 2>&1
sh "$ENV" run > "$TMP/run.txt" 2>&1
check "linux-env.sh run (cold) exit code 0" "[ $? -eq 0 ]"
grep -E "^OK|ERROR" "$TMP/run.txt" | tee -a "$LOG"
check "cold start reported" "grep -q 'OK: Métro Pocket window shown (cold start' '$TMP/run.txt'"
# `run` now opens the Métro Pocket MVP (TASK 009-C); these environment checks use the smoke app.
sh "$ENV" smoke > "$TMP/smoke.txt" 2>&1
check "smoke app built and shown (linux-env.sh smoke)" "[ $? -eq 0 ]"

echo "== 2. Real Linux environment"
sh "$ENV" versions > "$TMP/ver.txt" 2>&1; cat "$TMP/ver.txt" >> "$LOG"
check "Linux x86_64 (Ubuntu 24.04)" "grep -q 'os: Ubuntu 24.04.*x86_64' '$TMP/ver.txt'"
check "GTK 4.x and GLib 2.x found" "grep -q '^gtk4: 4\\.' '$TMP/ver.txt' && grep -q '^glib: 2\\.' '$TMP/ver.txt'"
check "time zone data: Europe/Paris" "grep -q 'TZ=Europe/Paris' '$TMP/ver.txt'"
check "app binary is an ELF x86-64 Linux executable" "inside readelf -h /work/build/mp-smoke | grep -q 'Machine:.*X86-64'"

echo "== 3. Unit checks (ctest), sanitizers, Valgrind"
inside sh -c 'cd /work/build && ctest --output-on-failure' > "$TMP/ctest.txt" 2>&1
check "ctest exit code 0" "[ $? -eq 0 ]"
check "ctest: 100% tests passed" "grep -q '100% tests passed' '$TMP/ctest.txt'"
inside sh -c 'cmake -S /src/linux-smoke -B /work/build-asan -G Ninja -DMP_SANITIZE=ON -DCMAKE_BUILD_TYPE=Debug >/dev/null && ninja -C /work/build-asan >/dev/null' > "$TMP/asan-build.txt" 2>&1
check "ASan + UBSan build" "[ $? -eq 0 ]"
inside sh -c 'ASAN_OPTIONS=detect_leaks=1:abort_on_error=1 UBSAN_OPTIONS=halt_on_error=1:print_stacktrace=1 /work/build-asan/smoke-test' > "$TMP/asan.txt" 2>&1
ASAN=$?
if [ $ASAN -ne 0 ] && grep -q "LeakSanitizer does not work under ptrace\|LeakSanitizer has encountered a fatal error" "$TMP/asan.txt"; then
  echo "  note: LeakSanitizer needs ptrace, which this container does not allow (all capabilities dropped); leaks are checked by Valgrind" | tee -a "$LOG"
  inside sh -c 'ASAN_OPTIONS=detect_leaks=0:abort_on_error=1 UBSAN_OPTIONS=halt_on_error=1:print_stacktrace=1 /work/build-asan/smoke-test' > "$TMP/asan.txt" 2>&1
  ASAN=$?
fi
check "smoke-test under ASan + UBSan: no error" "[ $ASAN -eq 0 ]"
inside sh -c 'valgrind --error-exitcode=9 --leak-check=full --errors-for-leak-kinds=definite --quiet /work/build/smoke-test' > "$TMP/vg.txt" 2>&1
check "smoke-test under Valgrind memcheck: no error, no definite leak" "[ $? -eq 0 ]"

echo "== 4. GUI: window, button, typing with accents, animation"
sh "$ENV" stop-app >/dev/null
docker exec -d -e MP_SMOKE_LOG=$TLOG "$NAME" sh -c 'dbus-run-session -- /work/build/mp-smoke >/tmp/metro-pocket/app.log 2>&1'
check "app ready and laid out (test log)" "wait_log ready 1 30"
WID=$(inside xdotool search --name 'Métro Pocket — Linux smoke' | head -1)
check "exactly one native X11 window: $WID" "[ -n '$WID' ] && [ \$(inside xdotool search --name 'Métro Pocket — Linux smoke' | wc -l) -eq 1 ]"
B=$(center button); F=$(center field)
inside xdotool mousemove $B click 1; inside xdotool mousemove $B click 1 click 1
check "3 mouse clicks on the button → clicks=3" "wait_log clicks 3 5"
inside xdotool mousemove $F click 1; sleep 0.3
inside xdotool type --delay 60 'Opéra Châtelet çà'
check "typed with accents → field = 'Opéra Châtelet çà'" "wait_log entry 'Opéra Châtelet çà' 5"
inside xdotool key BackSpace BackSpace; sleep 0.3
check "Backspace ×2 → 'Opéra Châtelet '" "wait_log entry 'Opéra Châtelet ' 5"
inside xdotool type --delay 60 'ê'
check "add 'ê' → 'Opéra Châtelet ê'" "wait_log entry 'Opéra Châtelet ê' 5"
shot "$TMP/a.png"; sleep 0.4; shot "$TMP/b.png"
check "animation: two screenshots 0.4 s apart differ" "! cmp -s '$TMP/a.png' '$TMP/b.png'"
cp "$TMP/b.png" "$EVID/smoke-app-typed.png"
check "app still running, no crash output" "inside pgrep -x mp-smoke >/dev/null && ! inside grep -qiE 'critical|segfault|error' /tmp/metro-pocket/app.log"

echo "== 4b. Through VNC (the Screen Sharing path: Mac 127.0.0.1:5902 → x11vnc → X → GTK), Mac keyboard mode"
PW="$HOME/Library/Caches/metro-pocket/linux/vnc-password"
vnc() { python3 "$ROOT/scripts/vnc-check.py" run "$@" > "$TMP/vnc.txt" 2>&1; V=$?; sed 's/^/  /' "$TMP/vnc.txt" | tee -a "$LOG"; return $V; }
fresh_app() { # restart the app in test-log mode and get the widget positions
  sh "$ENV" stop-app >/dev/null
  # Only the temporary test log inside the container (approved; exact path, no variables), so an old "ready=1"
  # is never read before the new app writes its own.
  docker exec metro-pocket-linux rm -f /tmp/metro-pocket/smoke-test.log
  docker exec -d -e MP_SMOKE_LOG=$TLOG "$NAME" sh -c 'dbus-run-session -- /work/build/mp-smoke >/tmp/metro-pocket/app.log 2>&1'
  wait_log ready 1 30 && B=$(center button | tr ' ' ,) && F=$(center field | tr ' ' ,)
}
python3 "$ROOT/scripts/vnc-check.py" auth-wrong 5902 > "$TMP/vnc0.txt" 2>&1
check "VNC 5902: wrong password refused" "[ $? -eq 0 ]"
check "VNC 5901 (former standard port) switched off" "! nc -z -G 2 127.0.0.1 5901"
check "app restarted for the VNC checks" "fresh_app"
vnc 5902 "$PW" colors click:$B click:$F "type:Gare de l'Est " key:0xe9 key:0xe8 key:0xea key:0xe0 key:0xe7 key:0xf4 key:0xf9 \
  +Shift_L key:0xc9 -Shift_L
check "VNC 5902: password login, screen colours match the app" "[ $V -eq 0 ]"
check "VNC 5902: pointer click → clicks=1" "wait_log clicks 1 5"
check "VNC 5902: accented keys sent as characters (French input source) → 'Gare de l'Est éèêàçôùÉ'" "wait_log entry \"Gare de l'Est éèêàçôùÉ\" 5"
check "keyboard map: no key added while typing (all French letters preloaded)" "! inside grep -q 'added missing keysym' /tmp/metro-pocket/x11vnc-5901.log"
fresh_app
vnc 5902 "$PW" click:$F "type:Opera " +Meta_L key:e -Meta_L key:e +Meta_L key:c -Meta_L +Meta_L key:i -Meta_L key:o \
  +Meta_L key:grave -Meta_L key:a +Alt_L key:u -Alt_L key:u "type: Nord!"
check "VNC 5902 (Mac Option): Option+e e, Option+c, Option+i o, Option+\` a, Option+u u → 'Opera éçôàü Nord!'" "wait_log entry 'Opera éçôàü Nord!' 5"

echo "== 4c. Clipboard through VNC (Mac ↔ Linux), Latin-1 and UTF-8 viewers"
fresh_app
vnc 5902 "$PW" click:$F "cut:Gare du Nord é" sleep:2 +Control_L key:v -Control_L
check "Mac → Linux, viewer sends Latin-1: Ctrl+V pastes 'Gare du Nord é'" "wait_log entry 'Gare du Nord é' 5"
vnc 5902 "$PW" click:$F +Control_L key:a -Control_L "type:Ch" key:0xe2 "type:telet " key:0xe7 +Control_L key:a key:c -Control_L "expectcut:Châtelet ç"
check "Linux → Mac (viewer is Latin-1): Ctrl+A, Ctrl+C sends 'Châtelet ç' to the viewer" "[ $V -eq 0 ]"
fresh_app
vnc 5902 "$PW" click:$F "cut8:Opéra œ € 한" sleep:2 +Control_L key:v -Control_L
check "Mac → Linux, viewer sends UTF-8: Ctrl+V pastes 'Opéra œ € 한'" "wait_log entry 'Opéra œ € 한' 5"
vnc 5902 "$PW" click:$F +Control_L key:a -Control_L "type:Gare " key:0x13bd +Control_L key:a key:c -Control_L "expectcut:Gare œ"
check "Linux → Mac (viewer is UTF-8): 'Gare œ' sent as UTF-8" "[ $V -eq 0 ]"
fresh_app
vnc 5902 "$PW" click:$F "type:Op" +Meta_L key:e -Meta_L key:e "type:ra" +Control_L key:a key:c -Control_L sleep:1.5 key:0xff57 +Control_L key:v -Control_L
check "inside Linux: Option-typed 'Opéra', Ctrl+C, End, Ctrl+V → 'OpéraOpéra'" "wait_log entry 'OpéraOpéra' 5"
check "no key log and no clipboard log (review diagnostics off)" "! inside test -e /tmp/metro-pocket/clipbridge.log && ! inside grep -q 'keyboard(' /tmp/metro-pocket/x11vnc-5901.log"

echo "== 5. Exit, warm start, VNC security"
Q=$(center quit); inside xdotool mousemove $Q click 1
check "'Quitter / Quit' button click → app process exits" "i=0; while inside pgrep -x mp-smoke >/dev/null; do i=\$((i+1)); [ \$i -gt 20 ] && break; sleep 0.5; done; ! inside pgrep -x mp-smoke >/dev/null"
check "app exited (window gone)" "! inside xdotool search --name 'Métro Pocket — Linux smoke' >/dev/null 2>&1"
sh "$ENV" restart-app > "$TMP/warm.txt" 2>&1
check "warm start: window shown again" "[ $? -eq 0 ]"
grep OK "$TMP/warm.txt" | tee -a "$LOG"
check "VNC published on 127.0.0.1:5902 only" "[ \"\$(docker port $NAME | tr '\\n' ' ')\" = '5901/tcp -> 127.0.0.1:5902 ' ]"
LAN=$(ipconfig getifaddr en0 2>/dev/null || true)
for p in 5902; do
  python3 - $p > "$TMP/rfb.txt" 2>&1 <<'PY'
import socket, sys
s = socket.create_connection(("127.0.0.1", int(sys.argv[1])), timeout=5)
ver = s.recv(12); s.sendall(b"RFB 003.008\n")
n = s.recv(1)[0]; types = list(s.recv(n))
print(ver.decode().strip(), types)
s.close()
PY
  cat "$TMP/rfb.txt" >> "$LOG"
  check "VNC $p requires a password (security type 2 only, no 'None')" "grep -q 'RFB 003.008 \\[2\\]' '$TMP/rfb.txt'"
  check "VNC $p not reachable from the network address ${LAN:-n/a}" "[ -z '$LAN' ] || ! nc -z -G 2 '$LAN' $p"
done
check "VNC password file is private (0600) and not in the repository" "[ \"\$(stat -f %Lp '$PW')\" = 600 ] && ! git -C '$ROOT' ls-files --error-unmatch '$PW' >/dev/null 2>&1"
check "password never printed by run/vnc output" "! grep -qF \"\$(cat '$PW')\" '$TMP/run.txt' '$LOG'"
check "container: not privileged, all capabilities dropped, no-new-privileges, 3 GB limit" \
  "[ \"\$(docker inspect -f '{{.HostConfig.Privileged}} {{.HostConfig.CapDrop}} {{.HostConfig.SecurityOpt}} {{.HostConfig.Memory}}' $NAME)\" = 'false [ALL] [no-new-privileges] 3221225472' ]"
check "only the build inputs mounted, all read-only (apps/linux, shared, fonts, golden, linux-smoke)" \
  "[ \"\$(docker inspect -f '{{range .Mounts}}{{.Destination}}:{{.RW}} {{end}}' $NAME | tr ' ' '\\n' | LC_ALL=C sort | tr '\\n' ' ')\" = ' /src/fonts:false /src/golden/mochi-v2-cells.json:false /src/linux-smoke:false /src/linux:false /src/shared:false ' ]"
docker stats --no-stream --format '{{.MemUsage}} {{.CPUPerc}}' "$NAME" | tee -a "$LOG" | sed 's/^/  container memory: /'

echo "== 6. Clear errors instead of waiting forever"
sh "$ENV" down >/dev/null
sh "$ENV" restart-app > "$TMP/err.txt" 2>&1; E=$?
check "restart-app with the container stopped: exit $E, 'ERROR:' message" "[ $E -ne 0 ] && grep -q '^ERROR:' '$TMP/err.txt'"
S=$(date +%s); sh "$ENV" run > "$TMP/run2.txt" 2>&1
check "run again (cold) exit 0 in $(( $(date +%s) - S )) s" "[ $? -eq 0 ]"
grep -E "^OK" "$TMP/run2.txt" | tee -a "$LOG"

echo "log: $LOG"
if [ $FAIL -eq 0 ]; then echo "LINUX TESTS: ALL PASSED"; exit 0; else echo "LINUX TESTS: FAILED"; exit 1; fi
