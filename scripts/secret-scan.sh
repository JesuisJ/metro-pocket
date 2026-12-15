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
#    Elsewhere (a Mac, a Claude Code cloud container) the values are collected at run time; generic environment
#    values that identify nobody are skipped (TASK 015-B): the allowed commit identities of check 6 and a short
#    exact list of shared account/host names ("root", "vm" in a cloud container). Any other user, host or e-mail
#    value is still searched for.
# noreply@github.com is GitHub's own committer for pull-request test merges and merges made on github.com.
ALLOWED_EMAIL_RE='@users\.noreply\.github\.com$|^noreply@anthropic\.com$|^noreply@github\.com$'   # check 6 uses the same list
GENERIC_IDS=" root runner ubuntu vm localhost "
# Skipped only on a real GitHub-hosted runner (runner user "runner", RUNNER_ENVIRONMENT=github-hosted). Setting
# GITHUB_ACTIONS=true on a Mac or in a cloud container does not switch the identity checks off.
LOCAL_IDS=1
[ "${GITHUB_ACTIONS:-}" = true ] && [ "${RUNNER_ENVIRONMENT:-}" = github-hosted ] && [ "$(id -un)" = runner ] && LOCAL_IDS=0
# Self-test hook: scripts/secret-scan-selftest.sh replaces the machine values with test values (MP_SCAN_SELFTEST=1).
# Fail closed: the hook works only in a throwaway repository, never in the repository that holds this scanner, so it
# cannot be used to skip the personal-data checks of the real scan (the scan stops with an error instead).
SCANNER_REPO=$(cd "$(dirname "$0")" && git rev-parse --show-toplevel 2>/dev/null)
if [ -n "${MP_SCAN_SELFTEST:-}" ] && [ "$(pwd -P)" = "$(cd "$SCANNER_REPO" 2>/dev/null && pwd -P)" ]; then
  echo "ERROR: MP_SCAN_SELFTEST is only for scripts/secret-scan-selftest.sh in a throwaway repository"
  echo "SECRET SCAN: FAILED - do not push"; exit 3
fi
if [ "${MP_SCAN_SELFTEST:-}" = 1 ]; then
  ID_EMAIL=${MP_SCAN_EMAIL:-}; ID_USER=${MP_SCAN_USER:-}; ID_HOST=${MP_SCAN_HOST:-}; LOCAL_IDS=1
else
  ID_EMAIL=$(git config --global user.email 2>/dev/null); ID_USER=$(id -un); ID_HOST=$(scutil --get LocalHostName 2>/dev/null || hostname -s)
fi
personal() { # personal <value>: true if the value could identify a person or a personal machine
  [ -n "$1" ] || return 1
  printf '%s\n' "$1" | grep -qE "$ALLOWED_EMAIL_RE" && return 1
  case "$GENERIC_IDS" in *" $1 "*) return 1 ;; esac
  return 0
}
[ $LOCAL_IDS -eq 1 ] && for V in "$ID_EMAIL" "$ID_USER" "$ID_HOST"; do
  personal "$V" || continue
  HITS=$(grep -nF "$V" "$TMP")
  [ -n "$HITS" ] && report "local identity value" "$HITS"
done
# 6) Commit identities must be the GitHub noreply address
BAD=$(git log --all --format="%ae%n%ce" | sort -u | grep -vE "$ALLOWED_EMAIL_RE")
[ -n "$BAD" ] && { echo "HIT: commit identity is not a noreply address"; FOUND=1; }
# 7) Text embedded in committed images / binaries
for f in $(git ls-files '*.png' '*.jpg' '*.jpeg' '*.pdf'); do
  IDS=""
  if [ $LOCAL_IDS -eq 1 ]; then for V in "$ID_USER" "$ID_HOST"; do personal "$V" && IDS="$IDS $V"; done; fi
  for V in $IDS "/Users/"; do
    [ -n "$V" ] && strings "$f" | grep -qF "$V" && { echo "HIT: identity text inside $f"; FOUND=1; }
  done
done

if [ $FOUND -eq 0 ]; then echo "SECRET SCAN: CLEAN"; exit 0; else echo "SECRET SCAN: FAILED - do not push"; exit 1; fi
