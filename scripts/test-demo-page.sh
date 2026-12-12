#!/bin/sh
# Checks the static showcase page docs/demo/index.html with the locally installed Google Chrome
# (headless, temporary profile, every network host blocked).
# Usage: sh scripts/test-demo-page.sh          -> page checks (PASS/FAIL, exit code)
#        sh scripts/test-demo-page.sh shots    -> page screenshots into docs/demo/screenshots/
set -e
ROOT=$(cd "$(dirname "$0")/.." && pwd)
DEMO="$ROOT/docs/demo"
CHROME="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
[ -x "$CHROME" ] || { echo "Google Chrome not found at $CHROME"; exit 2; }
PROFILE=$(mktemp -d)
trap 'rm -rf "$PROFILE"' EXIT
run() { "$CHROME" --headless=new --host-resolver-rules="MAP * ~NOTFOUND" --user-data-dir="$PROFILE" \
  --allow-file-access-from-files --disable-gpu --hide-scrollbars --no-first-run --lang=fr-FR "$@" 2>/dev/null; }

if [ "$1" = "shots" ]; then
  mkdir -p "$DEMO/screenshots"
  # Headless Chrome cannot open a window narrower than about 500 px, so the page is framed at the
  # exact width by docs/demo/tests/shot-harness.html and the picture is cropped afterwards.
  shot() { W=$2; [ "$W" -lt 600 ] && W=600
    run --virtual-time-budget=8000 --window-size="$W,$3" --screenshot="$DEMO/screenshots/$1.png" "file://$DEMO/tests/shot-harness.html?w=$2&h=$3&$4" >/dev/null
    [ "$W" -ne "$2" ] && sips -c "$3" "$2" "$DEMO/screenshots/$1.png" >/dev/null
    echo "saved docs/demo/screenshots/$1.png"; }
  shot desktop-fr 1280 1300 "lang=fr"
  shot desktop-en-platforms 1280 1100 "lang=en&target=platforms&platform=windows"
  shot desktop-fr-mochi 1280 800 "lang=fr&target=mochi&state=RUN"
  shot mobile-fr 390 1500 "lang=fr"
  shot mobile-en-platforms 390 1500 "lang=en&target=platforms&platform=android"
  shot desktop-en-zoom 1280 800 "lang=en&platform=linux&zoom=linux"
  exit 0
fi

OUT=$(run --virtual-time-budget=120000 --run-all-compositor-stages-before-draw --dump-dom "file://$DEMO/tests/demo-test.html" \
  | sed -n '/<pre id="out">/,/<\/pre>/p' | sed 's/<[^>]*>//g; s/&gt;/>/g; s/&lt;/</g; s/&amp;/\&/g')
echo "$OUT"
PASS=$(echo "$OUT" | grep -c '^PASS' || true)
FAIL=$(echo "$OUT" | grep -c '^FAIL' || true)
echo "PASS: $PASS  FAIL: $FAIL"
echo "$OUT" | grep -q '^DONE' || { echo "harness did not finish"; exit 1; }
[ "$FAIL" -eq 0 ] && [ "$PASS" -gt 0 ]
