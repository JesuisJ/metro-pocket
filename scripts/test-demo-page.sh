#!/bin/sh
# Checks the static showcase page docs/demo/index.html with the locally installed Google Chrome
# (headless, temporary profile, every network host blocked).
# Usage: sh scripts/test-demo-page.sh              -> page checks on docs/demo/index.html (PASS/FAIL, exit code)
#        sh scripts/test-demo-page.sh site <dir>   -> same checks on a built Pages site (scripts/build-pages.py)
#        sh scripts/test-demo-page.sh url <https>  -> same checks on the public page; only that host is reachable
#        sh scripts/test-demo-page.sh shots        -> page screenshots into docs/demo/screenshots/
set -e
ROOT=$(cd "$(dirname "$0")/.." && pwd)
DEMO="$ROOT/docs/demo"
# CHROME: path of the Chrome binary (TASK 015-D). Default: the Mac app; on a GitHub Ubuntu runner the workflow sets
# CHROME to the preinstalled google-chrome. CHROME_FLAGS: extra flags (the runner needs --no-sandbox: Ubuntu 24.04
# blocks the unprivileged user namespaces of Chrome's sandbox; the page is local and every network host stays blocked).
CHROME="${CHROME:-/Applications/Google Chrome.app/Contents/MacOS/Google Chrome}"
CHROME_FLAGS="${CHROME_FLAGS:-}"
[ -x "$CHROME" ] || { echo "Google Chrome not found at $CHROME (set CHROME)"; exit 2; }
PROFILE=$(mktemp -d)
trap 'rm -rf "$PROFILE"' EXIT
RULES="MAP * ~NOTFOUND"
BASE=""
case "$1" in
  site) [ -f "$2/index.html" ] || { echo "no index.html in $2"; exit 2; }
        BASE="file://$(cd "$2" && pwd)/index.html" ;;
  url)  case "$2" in https://*/) ;; *) echo "usage: url https://host/path/"; exit 2 ;; esac
        # A browser will not let a local checker read a page from another site, so a local proxy
        # (docs/demo/tests/public-proxy.py) puts the checker and the live public files on one
        # origin. Chrome itself can still reach no other host.
        PORTF=$(mktemp)
        python3 -I "$ROOT/docs/demo/tests/public-proxy.py" "$2" > "$PORTF" &
        PROXY=$!
        trap 'kill $PROXY 2>/dev/null; rm -rf "$PROFILE" "$PORTF"' EXIT
        for _ in 1 2 3 4 5 6 7 8 9 10; do [ -s "$PORTF" ] && break; sleep 0.5; done
        PORT=$(cat "$PORTF"); [ -n "$PORT" ] || { echo "proxy did not start"; exit 2; }
        RULES="MAP * ~NOTFOUND, EXCLUDE 127.0.0.1"
        CHECKER="http://127.0.0.1:$PORT/__test/demo-test.html"
        BASE="/" ;;
esac
# shellcheck disable=SC2086
run() { "$CHROME" $CHROME_FLAGS --headless=new --host-resolver-rules="$RULES" --user-data-dir="$PROFILE" \
  --allow-file-access-from-files --disable-gpu --hide-scrollbars --no-first-run --lang=fr-FR "$@" 2>/dev/null; }
enc() { python3 -I -c "import urllib.parse,sys;print(urllib.parse.quote(sys.argv[1],safe=''))" "$1"; }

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
  shot desktop-ko 1280 1300 "lang=ko"
  shot desktop-fr-design 1280 900 "lang=fr&target=design"
  shot mobile-ko-mochi 390 1500 "lang=ko&target=mochi"
  shot mobile-fr-compare 320 1300 "lang=fr&target=compare"
  exit 0
fi

OUT=$(run --virtual-time-budget=120000 --run-all-compositor-stages-before-draw --dump-dom "${CHECKER:-file://$DEMO/tests/demo-test.html}${BASE:+?base=$(enc "$BASE")}" \
  | sed -n '/<pre id="out">/,/<\/pre>/p' | sed 's/<[^>]*>//g; s/&gt;/>/g; s/&lt;/</g; s/&amp;/\&/g')
echo "$OUT"
PASS=$(echo "$OUT" | grep -c '^PASS' || true)
FAIL=$(echo "$OUT" | grep -c '^FAIL' || true)
echo "PASS: $PASS  FAIL: $FAIL"
echo "$OUT" | grep -q '^DONE' || { echo "harness did not finish"; exit 1; }
[ "$FAIL" -eq 0 ] && [ "$PASS" -gt 0 ]
