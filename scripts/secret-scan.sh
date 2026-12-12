#!/bin/sh
# Pre-push secret / personal-data scan for Métro Pocket.
# Scans the full Git history, staged changes and committed images.
# Exit code 0 = clean (push allowed). Any other exit code = STOP, do not push.
# Personal values are read from the local machine at run time and are never printed.
set -u
cd "$(git rev-parse --show-toplevel)" || exit 2
FOUND=0
TMP=$(mktemp); trap 'rm -f "$TMP"' EXIT
# The scanner itself contains the patterns, so it is excluded from the content scan.
EXCL=":(exclude)scripts/secret-scan.sh"
{ git log --all -p --no-color -- . "$EXCL"; git diff --cached --no-color -- . "$EXCL"; } > "$TMP" || exit 2

report() { echo "HIT: $1 ($(printf '%s\n' "$2" | wc -l | tr -d ' ') line(s))"; FOUND=1; }

# 1) Credentials and keys
# Case-insensitive (PRIM_API_KEY=…, apikey: …, Authorization: Bearer …). The separator also covers the forms used
# in this repository's code: "KEY": "…" (Swift/JSON), "KEY" to "…" (Kotlin), ["KEY"] = "…" (C#), KEY=… (.env/shell).
SEP="[]\"' ]*(:|=|[[:space:]]to[[:space:]])[\"' ]*"   # "]" first: inside [...] a backslash is not an escape (POSIX)
HITS=$(grep -nIiE "(api[_-]?key|secret|token|passw(or)?d|bearer)$SEP[A-Za-z0-9_/+=.-]{16,}|gh[pousr]_[A-Za-z0-9]{20,}|github_pat_[A-Za-z0-9_]{20,}|sk-[A-Za-z0-9]{20,}|AKIA[0-9A-Z]{16}|-----BEGIN [A-Z ]*PRIVATE KEY" "$TMP" | grep -vE "PRIM_API_KEY=$")
[ -n "$HITS" ] && report "credential pattern" "$HITS"
# 1a) Authorization header value: Bearer <token>
HITS=$(grep -nIiE "bearer[[:space:]]+[A-Za-z0-9._~+/=-]{16,}" "$TMP")
[ -n "$HITS" ] && report "bearer token" "$HITS"
# 1b) HTTP header with the PRIM key (any length): -H "apikey: <value>" / apikey: <value>, placeholders <…> and $VAR allowed
HITS=$(grep -nIiE "apikey[\"' ]*:[\"' ]*[A-Za-z0-9_/+=.-]{8,}" "$TMP")
[ -n "$HITS" ] && report "PRIM apikey header value" "$HITS"
# 2) Real .env files: in history, tracked now, or staged (only .env.example may be committed)
git log --all --name-only --format= | grep -E "(^|/)\.env(\.[^/]+)?$" | grep -vE "(^|/)\.env\.example$" >/dev/null && { echo "HIT: .env file in history"; FOUND=1; }
git ls-files --cached | grep -E "(^|/)\.env(\.[^/]+)?$" | grep -vE "(^|/)\.env\.example$" >/dev/null && { echo "HIT: .env file tracked or staged"; FOUND=1; }
# 2b) A local .env must stay ignored (its content is never read here)
[ -e .env ] && ! git check-ignore -q .env && { echo "HIT: .env exists but is not git-ignored"; FOUND=1; }
# 3) Local paths (case-sensitive: /Users/ is a macOS home path; github.com/users/ is allowed)
HITS=$(grep -nE "/Users/[A-Za-z]|/private/tmp/|/home/[a-z]" "$TMP")
[ -n "$HITS" ] && report "local filesystem path" "$HITS"
# 4) Personal mail domains (third-party licence contacts are allowed by exact match below)
HITS=$(grep -noiE "[A-Za-z0-9._%+-]+@(gmail|icloud|naver|daum|hanmail|yahoo|hotmail|outlook|me|live)\.[a-z.]+" "$TMP")
[ -n "$HITS" ] && report "personal e-mail address" "$HITS"
# 5) This machine's identity (values not printed). On a CI runner these are the runner's own generic values
#    ("runner", a random host name), which are not personal data, so checks 5 and 7 use them only locally.
LOCAL_IDS=1; [ "${GITHUB_ACTIONS:-}" = true ] && LOCAL_IDS=0
[ $LOCAL_IDS -eq 1 ] && for V in "$(git config --global user.email 2>/dev/null)" "$(id -un)" "$(scutil --get LocalHostName 2>/dev/null || hostname -s)"; do
  [ -z "$V" ] && continue
  # The GitHub noreply address is the required commit identity (check 6) and appears in every
  # "Author:" line of the history, so it is not personal data here.
  case "$V" in *@users.noreply.github.com) continue ;; esac
  HITS=$(grep -nF "$V" "$TMP")
  [ -n "$HITS" ] && report "local identity value" "$HITS"
done
# 6) Commit identities must be the GitHub noreply address
BAD=$(git log --all --format="%ae%n%ce" | sort -u | grep -vE "@users\.noreply\.github\.com$|^noreply@anthropic\.com$")
[ -n "$BAD" ] && { echo "HIT: commit identity is not a noreply address"; FOUND=1; }
# 7) Text embedded in committed images / binaries
for f in $(git ls-files '*.png' '*.jpg' '*.jpeg' '*.pdf'); do
  if [ $LOCAL_IDS -eq 1 ]; then IDS="$(id -un) $(scutil --get LocalHostName 2>/dev/null || hostname -s)"; else IDS=""; fi
  for V in $IDS "/Users/"; do
    [ -n "$V" ] && strings "$f" | grep -qF "$V" && { echo "HIT: identity text inside $f"; FOUND=1; }
  done
done

if [ $FOUND -eq 0 ]; then echo "SECRET SCAN: CLEAN"; exit 0; else echo "SECRET SCAN: FAILED - do not push"; exit 1; fi
