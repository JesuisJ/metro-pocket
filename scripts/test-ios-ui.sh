#!/bin/sh
# Runs the XCUITest suite on the iOS Simulator and exports its screenshots.
# Usage: sh scripts/test-ios-ui.sh [simulator name] [screenshot dir]
# The .xcresult goes to the scratch/temp folder (outside the iCloud-synced Desktop).
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DEVICE="${1:-iPhone 17 Pro}"
OUT="${2:-$ROOT/apps/ios/screenshots/uitest}"
RES="${TMPDIR:-/tmp}/metro-pocket-ios-uitests.xcresult"
rm -rf "$RES"
xcodebuild -project "$ROOT/apps/ios/MetroPocketiOS.xcodeproj" -scheme MetroPocketiOS \
  -destination "platform=iOS Simulator,name=$DEVICE" -resultBundlePath "$RES" test 2>&1 \
  | grep -E "Test Case|error:|Executed|TEST (SUCCEEDED|FAILED)|XCTAssert"
CODE=$?
rm -rf "$OUT"; mkdir -p "$OUT"
xcrun xcresulttool export attachments --path "$RES" --output-path "$OUT" >/dev/null 2>&1 || echo "attachment export failed"
# Rename UUID files to the screenshot names given in the tests (e.g. 06-state-RUN.png).
python3 -I - "$OUT" <<'PY'
import json, os, re, sys
out = sys.argv[1]
for t in json.load(open(os.path.join(out, "manifest.json"))):
    for a in t["attachments"]:
        name = re.sub(r"_\d+_[0-9A-F-]{36}", "", a["suggestedHumanReadableName"])
        os.rename(os.path.join(out, a["exportedFileName"]), os.path.join(out, name))
os.remove(os.path.join(out, "manifest.json"))
PY
ls "$OUT"
echo "RESULT: $RES"
