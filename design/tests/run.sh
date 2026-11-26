#!/bin/sh
# Re-run design prototype checks with the locally installed Google Chrome (headless, temporary profile).
# Usage: sh design/tests/run.sh            -> interaction tests (prints PASS/FAIL)
#        sh design/tests/run.sh shots      -> regenerate screenshots into design/screenshots/
set -e
DIR=$(cd "$(dirname "$0")/.." && pwd)
CHROME="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
PROFILE=$(mktemp -d)
trap 'rm -rf "$PROFILE"' EXIT
enc() { python3 -c "import urllib.parse,sys;print(urllib.parse.quote(sys.argv[1],safe=''))" "$1"; }
run() { "$CHROME" --headless=new --host-resolver-rules="MAP * ~NOTFOUND" --user-data-dir="$PROFILE" --allow-file-access-from-files --disable-gpu --hide-scrollbars "$@" 2>/dev/null; }
if [ "$1" = "shots" ]; then
  H="file://$DIR/tests/screenshot-harness.html"
  shot() { W=$3; [ "$W" -lt 600 ] && W=600
    run --virtual-time-budget=5000 --window-size=$W,$4 --screenshot="$DIR/screenshots/$1.png" "$H?w=$3&h=$4&src=$(enc "file://$DIR/$2")" >/dev/null
    [ "$W" -ne "$3" ] && sips -c "$4" "$3" "$DIR/screenshots/$1.png" >/dev/null; echo "saved $1.png"; }
  for c in a b c; do for s in home route settings; do shot "concept-$c-$s-mobile-fr" "concept-$c.html?embed=1&screen=$s&state=READY" 390 844; done; done
  for c in a b c; do shot "concept-$c-home-desktop-fr" "concept-$c.html?embed=1&screen=home&state=READY" 1280 800; done
  for c in a b c; do shot "concept-$c-home-mobile-en-deadline" "concept-$c.html?embed=1&screen=home&state=DEADLINE_PASSED&lang=en" 390 844; done
  shot concept-b-home-mobile-fr-unknown "concept-b.html?embed=1&screen=home&state=UNKNOWN" 390 844
  shot concept-c-home-mobile-fr-missed "concept-c.html?embed=1&screen=home&state=MISSED" 390 844
  shot concept-a-route-mobile-en-missed "concept-a.html?embed=1&screen=route&state=MISSED&lang=en" 390 844
  shot concept-d-mobile-home "concept-d.html?embed=1&screen=home&state=READY" 390 844
  shot concept-d-mobile-route "concept-d.html?embed=1&screen=route&state=READY" 390 844
  shot concept-d-mobile-settings "concept-d.html?embed=1&screen=settings&state=READY" 390 844
  shot concept-d-desktop "concept-d.html?embed=1&screen=home&state=READY" 1280 800
  shot concept-d-desktop-800 "concept-d.html?embed=1&screen=home&state=RUN" 800 600
  shot concept-d-desktop-route "concept-d.html?embed=1&screen=route&state=READY" 1280 800
  shot concept-d-compact "concept-d.html?embed=1&view=compact&state=READY" 420 640
  shot concept-d-hardware "concept-d.html?embed=1&view=hw&state=RUN" 420 600
  shot concept-d-mobile-320-en-deadline "concept-d.html?embed=1&screen=home&state=DEADLINE_PASSED&lang=en" 320 640
  shot concept-d-mobile-430-missed "concept-d.html?embed=1&screen=home&state=MISSED" 430 932
  shot concept-d-mobile-unknown "concept-d.html?embed=1&screen=home&state=UNKNOWN" 390 844
  run --virtual-time-budget=3000 --window-size=1100,820 --screenshot="$DIR/screenshots/concept-d-character-states.png" "file://$DIR/tests/mochi-sheet.html" >/dev/null; echo "saved concept-d-character-states.png"
  run --virtual-time-budget=8000 --window-size=1440,2400 --screenshot="$DIR/screenshots/index-desktop.png" "file://$DIR/index.html" >/dev/null; echo "saved index-desktop.png"
else
  OUT=$(run --virtual-time-budget=180000 --dump-dom "file://$DIR/tests/interaction-test.html?base=$(enc "file://$DIR")" | sed -n '/<pre id="out">/,/<\/pre>/p' | sed 's/<[^>]*>//g; s/&gt;/>/g')
  echo "$OUT"
  echo "PASS: $(echo "$OUT" | grep -c '^PASS')  FAIL: $(echo "$OUT" | grep -c '^FAIL')"
  echo "$OUT" | grep -q '^FAIL' && exit 1 || exit 0
fi
