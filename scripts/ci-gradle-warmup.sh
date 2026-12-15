#!/bin/sh
# Download the Gradle distribution and build plugins of apps/android before the checks (TASK 015-C).
#   sh scripts/ci-gradle-warmup.sh
# On GitHub runners the download of a plugin from the public Maven repositories failed now and then
# ("could not resolve plugin artifact … org.jetbrains.kotlin.android"), although the artifact exists. This step is not a
# test: it only fills the Gradle cache, and only a network or download error is retried (3 attempts, 20 s / 40 s pause).
# Any other error (for example dependency verification) stops at once. The tests themselves are never retried.
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
P="$ROOT/apps/android"
LOG="$(mktemp)"; trap 'rm -f "$LOG"' EXIT
n=1
while :; do
  # "help" configures both projects: Gradle distribution, settings and every build plugin are downloaded.
  if "$P/gradlew" -p "$P" --console=plain --no-daemon help > "$LOG" 2>&1; then
    echo "Gradle warm-up: OK (attempt $n)"; exit 0
  fi
  if grep -qiE "could not resolve plugin artifact|Could not (GET|HEAD|resolve)|Connection (reset|refused)|timed out|Received status code (4(08|29)|5[0-9][0-9])|Premature end|Remote host terminated" "$LOG" \
     && ! grep -q "Dependency verification failed" "$LOG"; then
    echo "Gradle warm-up: network/download error on attempt $n:"; grep -iE "could not|status code|timed out|wrong" "$LOG" | head -8 | sed 's/^/  /'
    [ $n -ge 3 ] && { echo "Gradle warm-up: FAILED after 3 attempts"; exit 1; }
    sleep $((20 * n)); n=$((n + 1)); continue
  fi
  echo "Gradle warm-up: FAILED (not a network error, not retried)"; tail -30 "$LOG"; exit 1
done
