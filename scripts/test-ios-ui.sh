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
# Boot first and wait until the device is fully up: starting the runner on a half-booted simulator
# failed with "Timed out waiting for AX loaded notification" / "crashed with signal term" (TASK 007-C).
BOOT_UDID=$(xcrun simctl list devices available | grep -F "$DEVICE (" | head -1 | grep -oE '[0-9A-F-]{36}' || true)
if [ -n "$BOOT_UDID" ]; then
  xcrun simctl boot "$BOOT_UDID" 2>/dev/null || true
  xcrun simctl bootstatus "$BOOT_UDID" -b >/dev/null 2>&1 || true
  sleep 20   # let SpringBoard and accessibility settle after boot
fi
xcodebuild -project "$ROOT/apps/ios/MetroPocketiOS.xcodeproj" -scheme MetroPocketiOS \
  -destination "platform=iOS Simulator,name=$DEVICE" -resultBundlePath "$RES" test 2>&1 \
  > "${TMPDIR:-/tmp}/metro-pocket-ios-uitests.log" 2>&1
CODE=$?
grep -E "Test Case|error:|Executed|TEST (SUCCEEDED|FAILED)|XCTAssert" "${TMPDIR:-/tmp}/metro-pocket-ios-uitests.log"
rm -rf "$OUT"; mkdir -p "$OUT"
xcrun xcresulttool export attachments --path "$RES" --output-path "$OUT" >/dev/null 2>&1 || echo "attachment export failed"
# Rename UUID files to the screenshot names given in the tests (e.g. 06-state-RUN.png).
# Failure attachments get names from XCTest such as: Debug description for `"settings-manual" TextField`.txt
# actions/upload-artifact rejects " : < > | * ? CR LF in paths (the whole upload failed, TASK 015-H), so those
# characters (and / \) become "_". Two names that end up equal keep both files (-2, -3, ...).
python3 -I - "$OUT" <<'PY'
import json, os, re, sys
out = sys.argv[1]
def safe(name):
    name = re.sub(r'[":<>|*?\r\n/\\]', "_", name).strip(" .") or "attachment"
    base, ext = os.path.splitext(name); n = 2
    while os.path.exists(os.path.join(out, name)):
        name = f"{base}-{n}{ext}"; n += 1
    return name
for t in json.load(open(os.path.join(out, "manifest.json"))):
    for a in t["attachments"]:
        name = safe(re.sub(r"_\d+_[0-9A-F-]{36}", "", a["suggestedHumanReadableName"]))
        os.rename(os.path.join(out, a["exportedFileName"]), os.path.join(out, name))
os.remove(os.path.join(out, "manifest.json"))
PY
ls "$OUT"
echo "RESULT: $RES"
# The XCUITest runner ("MetroPocketiOSUITests-Runner") is installed next to the app as a home-screen icon.
# Opened by hand it shows nothing and quits at once, which looks exactly like a crashing Métro Pocket
# (TASK 007-C). Remove it after every run; this deletes only the test tool, never the app or its data.
RUNNER=io.github.jesuisj.metropocket.ios.uitests.xctrunner
UDID=$(xcrun simctl list devices | grep -F "$DEVICE (" | grep Booted | head -1 | grep -oE '[0-9A-F-]{36}' || true)
if [ -n "$UDID" ]; then
  xcrun simctl uninstall "$UDID" "$RUNNER" 2>/dev/null || true
  if xcrun simctl listapps "$UDID" 2>/dev/null | grep -q "$RUNNER"; then echo "RUNNER STILL INSTALLED"; CODE=1
  else echo "runner removed from $DEVICE"; fi
fi
exit $CODE
