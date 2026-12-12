#!/bin/sh
# Métro Pocket Linux MVP check on GitHub Actions (TASK 009-C). Runs inside the metro-pocket-linux image, no VNC.
# Build, ctest (all shared fixtures, 3 process time zones), ASan + UBSan + LeakSanitizer and Valgrind on the core,
# then the real GTK 4 app on a virtual display: screens, language, address save + relaunch, error exits.
# The full local suite is scripts/test-linux-app.sh. A green run is NOT a GUI review (the reviewer uses VNC).
set -eu
OUT=${1:-/out}
B=/work/app
APP=$B/metro-pocket
CM="-DCMAKE_BUILD_TYPE=Debug -DMP_SHARED_DIR=/src/shared -DMP_FONTS_DIR=/src/fonts -DMP_GOLDEN_FILE=/src/golden/mochi-v2-cells.json"
step() { echo "::group::$1"; }
end() { echo "::endgroup::"; }
fail() { echo "ERROR: $*"; [ -f /tmp/metro-pocket/mvp.log ] && cat /tmp/metro-pocket/mvp.log; exit 1; }

step "build + ctest"
cmake -S /src/linux -B $B -G Ninja $CM
ninja -C $B
readelf -h $APP | grep -q 'Machine:.*X86-64'
(cd $B && ctest --output-on-failure)
end

step "ASan + UBSan (+ LeakSanitizer) on the core tests"
cmake -S /src/linux -B $B-asan -G Ninja $CM -DMP_SANITIZE=ON -DMP_BUILD_APP=OFF
ninja -C $B-asan
export UBSAN_OPTIONS=halt_on_error=1:print_stacktrace=1
if ! ASAN_OPTIONS=detect_leaks=1 $B-asan/test-core > /tmp/asan.txt 2>&1; then
  cat /tmp/asan.txt
  grep -q "LeakSanitizer does not work under ptrace\|LeakSanitizer has encountered a fatal error" /tmp/asan.txt || exit 1
  echo "note: LeakSanitizer unavailable without ptrace; leaks are checked by Valgrind"
  ASAN_OPTIONS=detect_leaks=0 $B-asan/test-core
fi
end

step "Valgrind on the core tests"
valgrind --error-exitcode=9 --leak-check=full --errors-for-leak-kinds=definite --quiet $B/test-core
end

step "negative check: a corrupted sweep reference must fail the C sweep test (isolated copy)"
sh /src/linux/tests/sweep-negative.sh /src/linux /src/shared /src/fonts /src/golden/mochi-v2-cells.json
end

step "error exits"
set +e
$APP --bogus 2>/tmp/e1; e1=$?
$APP --data-dir=/nonexistent 2>/tmp/e2; e2=$?
set -e
[ $e1 -eq 2 ] && grep -q '^ERROR: unknown option' /tmp/e1 || fail "bad option: exit $e1"
[ $e2 -eq 1 ] && grep -q '^ERROR: data folder not found' /tmp/e2 || fail "missing data: exit $e2"
end

step "GTK 4 app on a virtual display"
mkdir -p /tmp/metro-pocket
Xvfb :1 -screen 0 1280x800x24 -nolisten tcp -noreset >/tmp/metro-pocket/xvfb.log 2>&1 &
i=0; until xdotool getdisplaygeometry >/dev/null 2>&1; do i=$((i + 1)); [ $i -gt 40 ] && fail "Xvfb did not start"; sleep 0.5; done
L=/tmp/metro-pocket/mvp-test.log
S=/tmp/metro-pocket/ci-settings.ini
launch() {
  pkill -x metro-pocket 2>/dev/null || true; sleep 1; : > $L
  MP_TEST_LOG=$L dbus-run-session -- $APP --settings=$S "$@" >/tmp/metro-pocket/mvp.log 2>&1 &
  i=0; until grep -q '^widgets=end' $L 2>/dev/null; do i=$((i + 1)); [ $i -gt 60 ] && fail "app not ready"; sleep 0.5; done
}
state() { grep '^state=' $L | tail -1; }
drawn() { awk '/^state=/{s=NR} /^widgets=end/{w=NR} END{exit !(w>s)}' $L; }
wait_state() {
  i=0; until state | grep -q -- "$1" && drawn; do i=$((i + 1)); [ $i -gt 40 ] && fail "expected '$1', got '$(state)'"; sleep 0.5; done
}
pos() { awk -v n="$1" '/^widgets=begin/{delete b} /^w=/{s=substr($0,3); k=s; sub(/=.*/,"",k); v=s; sub(/^[^=]*=/,"",v); b[k]=v} END{if(n in b) print b[n]}' $L \
  | awk -F, '{print int($1+$3/2), int($2+$4/2)}'; }
# Same click as scripts/test-linux-app.sh (TASK 011-E): press only once the app reports the pointer over the target,
# and hold the button 50 ms like a real click (a 1 ms XTEST click was sometimes cancelled by GTK under load).
click() {
  c=$(pos "$1"); [ -n "$c" ] || fail "no widget $1"
  n0=$(wc -l < $L); xdotool mousemove 1 1 sleep 0.1 mousemove $c
  i=0; until tail -n +$((n0 + 1)) $L | grep '^hover=' | tail -1 | grep -qF "|$1|"; do
    i=$((i + 1)); [ $i -gt 20 ] && fail "the app did not report the pointer over $1"; sleep 0.25; done
  xdotool mousedown 1 sleep 0.05 mouseup 1
}

launch --reset --size=1000x720 --lang=fr
wait_state 'screen=home layout=regular lang=fr scenario=READY mochi=READY'
click tab-route; wait_state 'screen=route'
click tab-settings; wait_state 'screen=settings'
click lang-en; wait_state 'screen=settings layout=regular lang=en'
grep -q '^language=en' $S || fail "language not saved"
click settings-address; sleep 0.3
xdotool type --delay 30 "8 rue de l'Exemple, 94300 Vincennes"   # fictional
click settings-save
i=0; until grep -q '^save=ok' $L; do i=$((i + 1)); [ $i -gt 20 ] && fail "save"; sleep 0.3; done
launch --size=400x800
wait_state 'screen=home layout=narrow lang=en'
grep -q '^address_set=1' $L || fail "address not restored"
grep -q 'Exemple' $L && fail "the test log contains the address"
for sc in IDLE RUN DEADLINE_PASSED MISSED UNKNOWN; do launch --scenario=$sc --pause; wait_state "scenario=$sc mochi=$sc "; done
launch --scenario=READY --pause --size=1280x800
wait_state 'layout=wide'
grep -qiE 'CRITICAL|WARNING' /tmp/metro-pocket/mvp.log && fail "GTK warning"
mkdir -p "$OUT"; xwd -root -silent -display :1 > "$OUT/mvp.xwd"
echo "GUI checks passed"
end
