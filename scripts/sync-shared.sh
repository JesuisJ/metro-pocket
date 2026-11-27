#!/bin/sh
# Copies the shared data contract, fixtures, translations and fonts into the macOS Swift package.
# shared/ and design/assets/fonts/ stay the source of truth; a unit test fails if the copies drift.
set -eu
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
CORE="$ROOT/apps/macos/Sources/MetroPocketCore/Resources"
UI="$ROOT/apps/macos/Sources/MetroPocketUI/Resources"
# Overwrite in place (no rm -rf): deleting folders inside a synced Desktop created "file 2" duplicates.
mkdir -p "$CORE/fixtures" "$CORE/translations" "$CORE/tokens" "$UI/Fonts"
cp "$ROOT"/shared/test-fixtures/*.json "$CORE/fixtures/"
cp "$ROOT/shared/translations/strings.json" "$CORE/translations/"
cp "$ROOT/shared/design-tokens/tokens.json" "$CORE/tokens/tokens.json"
cp "$ROOT"/design/assets/fonts/*.ttf "$ROOT"/design/assets/fonts/OFL-*.txt "$UI/Fonts/"
echo "synced shared/ -> apps/macos resources"
