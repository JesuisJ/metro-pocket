#!/bin/sh
# Self-test for scripts/secret-scan.sh (TASK 011-E). Proves the scan blocks a PRIM key before it can be pushed.
#   sh scripts/secret-scan-selftest.sh      # exit 0 only if every case behaves as expected
# Each case runs the real scanner in a throwaway Git repository under a temporary folder. The fake keys are
# random values generated at run time (prefixed FAKE), so neither this file nor its output holds a key, and
# the project repository is never touched. No real token is requested, read or used.
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SCAN="$ROOT/scripts/secret-scan.sh"
W="$(mktemp -d)"; trap 'rm -rf "$W"' EXIT INT TERM
FAKE="FAKE$(python3 -c 'import secrets; print(secrets.token_hex(14))')"   # 32 characters, like an API token
SHORT="FAKE$(python3 -c 'import secrets; print(secrets.token_hex(3))')"   # 10 characters
PASS=0; FAIL=0
ok() { echo "PASS  $1"; PASS=$((PASS + 1)); }
ko() { echo "FAIL  $1"; FAIL=$((FAIL + 1)); }

# repo <name>: a new repository with a clean base commit (noreply identity, like the real one)
repo() {
  R="$W/$1"; mkdir -p "$R"; cd "$R" || exit 2
  git init -q -b main
  git config user.name test; git config user.email 0+test@users.noreply.github.com
  printf '.env\n.env.*\n!.env.example\n' > .gitignore
  printf 'PRIM_API_KEY=\nMETRO_POCKET_DEMO=0\n' > .env.example
  git add -A; git commit -qm base
}
commit() { git add -A; git -c user.email=0+test@users.noreply.github.com commit -qm case; }
# expect <label> <0|1> [HIT text]: run the scanner here; output never echoed unless the case fails
expect() {
  out="$(GITHUB_ACTIONS=true sh "$SCAN" 2>&1)"; code=$?
  if [ "$2" = 0 ]; then
    if [ $code -eq 0 ] && echo "$out" | grep -q '^SECRET SCAN: CLEAN$'; then ok "$1"; else ko "$1"; echo "$out" | grep '^HIT' | sed 's/^/      /'; fi
  else
    if [ $code -ne 0 ] && echo "$out" | grep -qF "HIT: $3"; then ok "$1"; else ko "$1 (exit $code)"; fi
  fi
  # the scanner reports kinds and line counts only, never the value
  echo "$out" | grep -qF "$FAKE" && ko "$1: fake key printed by the scanner"
  cd "$W" || exit 2
}

repo clean
cat > app.kt <<EOF
val demo = ProviderFactory.choose(mapOf("PRIM_API_KEY" to "x"))
val tokens = loadTokens("tokens/tokens.json")
EOF
commit; echo "PRIM_API_KEY=$FAKE" > .env   # local, ignored, never committed
expect "clean repository with an ignored local .env and dummy test values → CLEAN, exit 0" 0

repo dotenv-style; echo "PRIM_API_KEY=$FAKE" > config.txt; commit
expect "PRIM_API_KEY=<fake key> committed in a file → blocked" 1 "credential pattern"
repo lowercase; echo "prim_api_key = \"$FAKE\"" > settings.ini; commit
expect "lower-case key name with quotes and spaces → blocked" 1 "credential pattern"
repo kotlin; echo "val env = mapOf(\"PRIM_API_KEY\" to \"$FAKE\")" > Env.kt; commit
expect "Kotlin map  \"PRIM_API_KEY\" to \"<fake>\" → blocked" 1 "credential pattern"
repo csharp; echo "env[\"PRIM_API_KEY\"] = \"$FAKE\";" > Env.cs; commit
expect "C# indexer  [\"PRIM_API_KEY\"] = \"<fake>\" → blocked" 1 "credential pattern"
repo swift; echo "let env = [\"PRIM_API_KEY\": \"$FAKE\"]" > Env.swift; commit
expect "Swift dictionary  \"PRIM_API_KEY\": \"<fake>\" → blocked" 1 "credential pattern"
repo header; echo "curl -H \"apikey: $SHORT\" https://example.invalid/" > call.sh; commit
expect "HTTP header  apikey: <short fake> (10 chars) in a script → blocked" 1 "PRIM apikey header value"
repo bearer; echo "Authorization: Bearer $FAKE" > request.log; git add -f request.log; git -c user.email=0+test@users.noreply.github.com commit -qm case
expect "log line  Authorization: Bearer <fake> (force-added) → blocked" 1 "bearer token"
repo staged; echo "PRIM_API_KEY=$FAKE" > notes.md; git add notes.md
expect "fake key only staged (not committed yet) → blocked" 1 "credential pattern"
repo env-committed; printf 'PRIM_API_KEY=\n' > .env; git add -f .env; git -c user.email=0+test@users.noreply.github.com commit -qm case
expect ".env file force-added and committed (even empty) → blocked" 1 ".env file in history"
repo env-variant; printf 'PRIM_API_KEY=\n' > .env.staging; git add -f .env.staging
expect ".env.staging staged → blocked" 1 ".env file tracked or staged"
repo env-not-ignored; printf '' > .gitignore; commit; echo "PRIM_API_KEY=$FAKE" > .env
expect ".env present but no longer git-ignored → blocked" 1 ".env exists but is not git-ignored"
repo history; echo "PRIM_API_KEY=$FAKE" > old.txt; commit; git rm -q old.txt; commit
expect "fake key committed then deleted (still in history) → blocked" 1 "credential pattern"
repo identity; git -c user.email=someone@example.com commit -q --allow-empty -m personal
expect "commit author is not a noreply address → blocked" 1 "commit identity is not a noreply address"

echo "$PASS passed, $FAIL failed"
[ $FAIL -eq 0 ]
