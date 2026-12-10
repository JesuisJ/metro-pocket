#!/bin/sh
# Runs inside the metro-pocket-linux image on GitHub Actions (no VNC there). Exit 0 only if all steps pass.
# Same checks as scripts/test-linux.sh steps 2–4: build, ctest, ASan/UBSan, Valgrind, real X window, click, typing.
# A build success here is NOT a GUI review; the screenshot is uploaded as an artifact for reference only.
set -eu
OUT=${1:-/out}
B=/work/build
step() { echo "::group::$1"; }
end() { echo "::endgroup::"; }

step "versions"
. /etc/os-release; echo "$PRETTY_NAME $(uname -m)"; gcc -dumpfullversion; cmake --version | head -1
pkg-config --modversion gtk4 glib-2.0 json-glib-1.0; valgrind --version
end

step "build + ctest"
cmake -S /src/linux-smoke -B $B -G Ninja -DCMAKE_BUILD_TYPE=Debug
ninja -C $B
readelf -h $B/mp-smoke | grep -q 'Machine:.*X86-64'
(cd $B && ctest --output-on-failure)
end

step "ASan + UBSan"
cmake -S /src/linux-smoke -B $B-asan -G Ninja -DMP_SANITIZE=ON -DCMAKE_BUILD_TYPE=Debug
ninja -C $B-asan
export UBSAN_OPTIONS=halt_on_error=1:print_stacktrace=1
if ! ASAN_OPTIONS=detect_leaks=1:abort_on_error=1 $B-asan/smoke-test > /tmp/asan.txt 2>&1; then
  cat /tmp/asan.txt
  # LeakSanitizer needs ptrace, which the container does not allow (all capabilities dropped): leaks are checked by Valgrind.
  grep -q "LeakSanitizer does not work under ptrace\|LeakSanitizer has encountered a fatal error" /tmp/asan.txt || exit 1
  echo "note: LeakSanitizer unavailable without ptrace; running ASan/UBSan without leak detection"
  ASAN_OPTIONS=detect_leaks=0:abort_on_error=1 $B-asan/smoke-test
fi
end

step "Valgrind"
valgrind --error-exitcode=9 --leak-check=full --errors-for-leak-kinds=definite --quiet $B/smoke-test
end

step "GUI on a virtual display"
mkdir -p /tmp/metro-pocket
Xvfb :1 -screen 0 1280x800x24 -nolisten tcp -noreset >/tmp/metro-pocket/xvfb.log 2>&1 &
i=0; until xdotool getdisplaygeometry >/dev/null 2>&1; do i=$((i + 1)); [ $i -gt 40 ] && { echo "ERROR: Xvfb did not start"; exit 1; }; sleep 0.5; done
# Same keyboard map as the review session (US Mac + all French letters preloaded).
setxkbmap -I/usr/local/share/metro-pocket/xkb -layout metropocket -print | xkbcomp -w 0 -I/usr/local/share/metro-pocket/xkb - :1
L=/tmp/metro-pocket/smoke-test.log
MP_SMOKE_LOG=$L dbus-run-session -- $B/mp-smoke >/tmp/metro-pocket/app.log 2>&1 &
val() { grep "^$1=" $L 2>/dev/null | tail -1 | cut -d= -f2-; }
wait_val() { i=0; until [ "$(val "$1")" = "$2" ]; do i=$((i + 1)); [ $i -gt $(( $3 * 2 )) ] && { echo "ERROR: $1 is '$(val "$1")', expected '$2'"; exit 1; }; sleep 0.5; done; }
wait_val ready 1 30
ctr() { echo "$(val "$1")" | awk -F, '{print $1 + int($3 / 2), $2 + int($4 / 2)}'; }
xdotool mousemove $(ctr button) click 1 click 1 click 1
wait_val clicks 3 5
xdotool mousemove $(ctr field) click 1; sleep 0.3
xdotool type --delay 60 'Opéra Châtelet çà'
wait_val entry 'Opéra Châtelet çà' 5
xdotool key BackSpace BackSpace
wait_val entry 'Opéra Châtelet ' 5
mkdir -p "$OUT"; xwd -root -silent -display :1 > "$OUT/smoke.xwd"
echo "GUI checks passed"
end
