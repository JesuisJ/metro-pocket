#!/usr/bin/env python3
"""Write ARTIFACT-INFO.txt next to a CI build artifact (TASK 015-F). Standard library only, no secrets read.

    python3 -I scripts/ci-artifact-info.py --file <artifact> --platform <name> --arch <cpu> --tests "<result>" \
        --run "<how to run>" --signing "<status>" --retention <days> [--note "<text>"] --out <dir>

Records: platform and CPU architecture, commit SHA, workflow run, build environment (runner image), size, SHA-256,
test result, how to run, signing status, retention. Only public CI facts are written: no user name, path of a
personal machine, token or key.
"""
import argparse, hashlib, os, platform, sys, time

ap = argparse.ArgumentParser()
for k in ["file", "platform", "arch", "tests", "run", "signing", "retention", "out"]:
    ap.add_argument("--" + k, required=True)
ap.add_argument("--note", default="")
a = ap.parse_args()

h = hashlib.sha256()
with open(a.file, "rb") as f:
    for chunk in iter(lambda: f.read(1 << 20), b""):
        h.update(chunk)
size = os.path.getsize(a.file)
env = os.environ
repo, run_id = env.get("GITHUB_REPOSITORY", "?"), env.get("GITHUB_RUN_ID", "?")
event = env.get("GITHUB_EVENT_NAME", "?")
kind = ("pull-request verification build (not reviewed, not for distribution)" if event == "pull_request"
        else "main test build of reviewed code (not an official release)")
lines = [
    "Métro Pocket — CI build artifact",
    f"kind:          {kind}",
    f"platform:      {a.platform}",
    f"cpu:           {a.arch}",
    f"file:          {os.path.basename(a.file)}",
    f"size:          {size} bytes ({size / 1048576:.1f} MiB)",
    f"sha256:        {h.hexdigest()}",
    f"commit:        {env.get('GITHUB_SHA', '?')}",
    f"ref:           {env.get('GITHUB_REF', '?')} ({event})",
    f"workflow run:  https://github.com/{repo}/actions/runs/{run_id} (attempt {env.get('GITHUB_RUN_ATTEMPT', '?')})",
    f"build env:     GitHub-hosted runner {env.get('ImageOS', env.get('RUNNER_OS', '?'))} image {env.get('ImageVersion', '?')}, {platform.machine()}",
    f"built (UTC):   {time.strftime('%Y-%m-%dT%H:%M:%SZ', time.gmtime())}",
    f"tests:         {a.tests}",
    f"how to run:    {a.run}",
    f"signing:       {a.signing}",
    f"retention:     {a.retention} days (GitHub Actions artifact, then deleted automatically)",
    "data:          DEMO data only. No API key, token or personal data inside. PRIM (live data) is not connected.",
]
if a.note:
    lines.append(f"note:          {a.note}")
os.makedirs(a.out, exist_ok=True)
with open(os.path.join(a.out, "ARTIFACT-INFO.txt"), "w", encoding="utf-8", newline="\n") as f:  # LF on every OS (the Windows runner wrote CRLF)
    f.write("\n".join(lines) + "\n")
print("\n".join(lines))
if "GITHUB_STEP_SUMMARY" in env:
    with open(env["GITHUB_STEP_SUMMARY"], "a", encoding="utf-8") as f:
        f.write(f"### Artifact: {a.platform} ({a.arch})\n```\n" + "\n".join(lines) + "\n```\n")
