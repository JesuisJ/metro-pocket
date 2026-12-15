#!/bin/sh
# Self-test for scripts/secret-scan.sh (TASK 011-E, 015-B). Proves the scan blocks a PRIM key and personal identity
# values before they can be pushed, and passes a normal cloud container (user root, host vm, noreply e-mails).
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

# ---- Machine identity (TASK 015-B). The scanner normally reads the e-mail, user and host of the machine it runs on;
# MP_SCAN_SELFTEST=1 lets these cases give test values instead (random, so no real name is written here).
PUSER="u$(python3 -c 'import secrets; print(secrets.token_hex(4))')"     # a personal-looking user name
PHOST="h$(python3 -c 'import secrets; print(secrets.token_hex(4))')-mbp" # a personal-looking host name
PMAIL="$PUSER@example.org"                                              # a personal (non-noreply) e-mail
# idexpect <label> <0|1> [HIT text] <email> <user> <host>: like expect, with machine identity values
idexpect() {
  out="$(MP_SCAN_SELFTEST=1 MP_SCAN_EMAIL="$4" MP_SCAN_USER="$5" MP_SCAN_HOST="$6" sh "$SCAN" 2>&1)"; code=$?
  if [ "$2" = 0 ]; then
    if [ $code -eq 0 ] && echo "$out" | grep -q '^SECRET SCAN: CLEAN$'; then ok "$1"; else ko "$1"; echo "$out" | grep '^HIT' | sed 's/^/      /'; fi
  else
    if [ $code -ne 0 ] && echo "$out" | grep -qF "HIT: $3"; then ok "$1"; else ko "$1 (exit $code)"; fi
  fi
  for v in "$PUSER" "$PHOST"; do echo "$out" | grep -qF "$v" && ko "$1: identity value printed by the scanner"; done
  cd "$W" || exit 2
}
# a file that looks like a PNG and carries the given text (like a screenshot with a name in its metadata)
png() { printf '\211PNG\r\n\032\n%s\000tEXt%s\000' "$2" "$2" > "$1"; }

repo cloud
cat > ci.sh <<'EOF'
ROOT="$(cd "$(dirname "$0")/.." && pwd)"   # the word root, and the letters vm as in "nvm", "jvm"
# runs as root on a vm; Co-Authored-By: Claude <noreply@anthropic.com>
EOF
png shot.png "root vm runner"; commit
git -c user.name=Claude -c user.email=noreply@anthropic.com commit -q --allow-empty -m "cloud commit"
idexpect "cloud container (user root, host vm, git e-mail noreply@anthropic.com), words root/vm in files and images → CLEAN" 0 "" "noreply@anthropic.com" root vm
repo runner; echo "runner ubuntu localhost" > notes.txt; commit
idexpect "generic runner values (user runner, host localhost) → CLEAN" 0 "" "" runner localhost
repo user-in-text; echo "see the log of $PUSER for details" > notes.md; commit
idexpect "personal user name inside a committed file → blocked" 1 "local identity value" "" "$PUSER" "$PHOST"
repo host-in-text; echo "built on $PHOST" > build.txt; commit
idexpect "personal host name inside a committed file → blocked" 1 "local identity value" "" root "$PHOST"
repo mail-in-text; echo "contact: $PMAIL" > README.txt; commit
idexpect "personal git e-mail inside a committed file → blocked" 1 "local identity value" "$PMAIL" root vm
repo user-in-image; png screen.png "$PUSER"; commit
idexpect "personal user name inside a committed image → blocked" 1 "identity text inside" "" "$PUSER" vm
repo path-in-text; echo "cd /Users/$PUSER/projects" > howto.md; commit
idexpect "personal home path /Users/<name> inside a file → blocked (also in a cloud container)" 1 "local filesystem path" "noreply@anthropic.com" root vm
repo home-path; echo "log: /home/$PUSER/app.log" > run.log; git add -f run.log; git -c user.email=0+test@users.noreply.github.com commit -qm case
idexpect "Linux home path /home/<name> → blocked" 1 "local filesystem path" "" root vm
repo key-in-cloud; echo "PRIM_API_KEY=$FAKE" > config.txt; commit
idexpect "fake key committed from a cloud container → blocked" 1 "credential pattern" "noreply@anthropic.com" root vm
repo web-merge
GIT_COMMITTER_EMAIL=noreply@github.com GIT_COMMITTER_NAME=GitHub git -c user.email=0+test@users.noreply.github.com commit -q --allow-empty -m "Merge pull request #1"
idexpect "merge committed by GitHub (committer noreply@github.com, pull-request test merge or web merge) → CLEAN" 0 "" "" root vm
repo github-lookalike; git -c user.email=someone@github.com commit -q --allow-empty -m "not GitHub's noreply"
idexpect "commit author someone@github.com (not the noreply address) → blocked" 1 "commit identity is not a noreply address" "" root vm
repo root-mail; git -c user.email=root@vm commit -q --allow-empty -m "container default identity"
idexpect "commit author root@vm (container default, not noreply) → blocked" 1 "commit identity is not a noreply address" "noreply@anthropic.com" root vm

# ---- The test hooks cannot switch the real scan's personal-data checks off (TASK 015-B review)
cd "$ROOT" || exit 2
out="$(MP_SCAN_SELFTEST=1 MP_SCAN_EMAIL= MP_SCAN_USER= MP_SCAN_HOST= sh "$SCAN" 2>&1)"; code=$?
if [ $code -ne 0 ] && echo "$out" | grep -q '^ERROR: MP_SCAN_SELFTEST is only for'; then ok "MP_SCAN_SELFTEST=1 on the project repository → refused, exit $code (no bypass)"; else ko "MP_SCAN_SELFTEST=1 on the project repository was not refused (exit $code)"; fi
out="$(MP_SCAN_SELFTEST=0 sh "$SCAN" 2>&1)"; code=$?
if [ $code -ne 0 ] && echo "$out" | grep -q '^ERROR: MP_SCAN_SELFTEST is only for'; then ok "MP_SCAN_SELFTEST set to any value on the project repository → refused"; else ko "MP_SCAN_SELFTEST=0 on the project repository was not refused (exit $code)"; fi
cd "$W" || exit 2
repo fake-actions; echo "see the log of $PUSER for details" > notes.md; commit
if [ "$(id -un)" != runner ]; then
  out="$(GITHUB_ACTIONS=true RUNNER_ENVIRONMENT=github-hosted MP_SCAN_SELFTEST=1 MP_SCAN_USER="$PUSER" MP_SCAN_HOST="$PHOST" sh "$SCAN" 2>&1)"; code=$?
  if [ $code -ne 0 ] && echo "$out" | grep -qF "HIT: local identity value"; then ok "GITHUB_ACTIONS=true faked outside a GitHub runner → personal user name still blocked"; else ko "faked GITHUB_ACTIONS switched the identity check off (exit $code)"; fi
else
  echo "SKIP  faked-GITHUB_ACTIONS case: this is a real GitHub-hosted runner (identity checks are local-only here by design; not counted)"
fi
cd "$W" || exit 2

echo "$PASS passed, $FAIL failed"
[ $FAIL -eq 0 ]
