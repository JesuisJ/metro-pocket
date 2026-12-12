#!/bin/sh
# Negative check for the C sweep test (TASK 011-E): the test must FAIL when the independent reference is wrong.
# Runs inside the Linux container (local: scripts/test-linux-app.sh, CI: tools/linux-env/ci-app-check.sh).
#   sh sweep-negative.sh <apps/linux source> <shared dir> <fonts dir> <mochi golden file>
# Isolated: works on a copy of shared/ under a temporary folder and a separate core-only build. The real
# shared/expected/sweep.txt is never written (it is mounted read-only in the container anyway).
# 1. copy shared/, change line 100 column 4 (Mochi state) of expected/sweep.txt to XXX
# 2. /rules/sweep-matches-reference must fail and report line 100
# 3. restore the pristine copy: the same test binary must pass again
set -eu
SRC=$1 SHARED=$2 FONTS=$3 GOLDEN=$4
W=$(mktemp -d /tmp/mp-sweep-neg.XXXXXX)
trap 'rm -rf "$W"' EXIT
cp -R "$SHARED" "$W/shared"
REF="$W/shared/expected/sweep.txt"
cp "$REF" "$W/pristine.txt"
awk -F'|' -v OFS='|' 'NR==100{$4="XXX"}1' "$W/pristine.txt" > "$REF"
[ "$(cmp -l "$W/pristine.txt" "$REF" | wc -l)" -gt 0 ] || { echo "ERROR: corruption did not change the file"; exit 1; }
[ "$(diff "$W/pristine.txt" "$REF" | grep -c '^<')" -eq 1 ] || { echo "ERROR: corruption must change exactly one line"; exit 1; }

cmake -S "$SRC" -B "$W/build" -G Ninja -DCMAKE_BUILD_TYPE=Debug -DMP_BUILD_APP=OFF \
  -DMP_SHARED_DIR="$W/shared" -DMP_FONTS_DIR="$FONTS" -DMP_GOLDEN_FILE="$GOLDEN" > "$W/cmake.log" 2>&1 \
  || { cat "$W/cmake.log"; exit 1; }
ninja -C "$W/build" test-core > "$W/ninja.log" 2>&1 || { cat "$W/ninja.log"; exit 1; }

set +e
"$W/build/test-core" -p /rules/sweep-matches-reference > "$W/bad.txt" 2>&1; BAD=$?
set -e
if [ $BAD -eq 0 ]; then cat "$W/bad.txt"; echo "ERROR: sweep test passed with a corrupted reference"; exit 1; fi
grep -q 'line 100' "$W/bad.txt" || { cat "$W/bad.txt"; echo "ERROR: failure does not point at line 100"; exit 1; }
grep -q '1 differing' "$W/bad.txt" || { cat "$W/bad.txt"; echo "ERROR: expected exactly 1 differing line"; exit 1; }
echo "negative: corrupted reference → sweep test failed (exit $BAD), 1 differing line, line 100 reported"

cp "$W/pristine.txt" "$REF"
"$W/build/test-core" -p /rules/sweep-matches-reference > "$W/good.txt" 2>&1 || { cat "$W/good.txt"; echo "ERROR: restored reference does not pass"; exit 1; }
echo "restored: same binary, pristine reference → sweep test passed"
echo "SWEEP NEGATIVE CHECK: OK"
