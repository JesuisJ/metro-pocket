#!/usr/bin/env python3
"""Decide which CI areas a change needs (TASK 015-E quality gate).

    python3 -I scripts/ci-changes.py --base <sha> --head <sha>   # prints key=value lines for $GITHUB_OUTPUT
    python3 -I scripts/ci-changes.py --all                       # every area (main pushes, manual runs)
    python3 -I scripts/ci-changes.py --self-test                 # checks the rules below, exit 0 if all pass

The path patterns of each area are listed in AREA_PATHS below (the former path filters of the workflows, which are now
reusable workflows called only by .github/workflows/ci.yml). Patterns follow GitHub's glob rules for paths: `*` does not cross
'/', `**` does. A change to shared/, to this script or to the gate workflow needs every area. `secrets` is always needed.
Standard library only.
"""
import os, re, subprocess, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
# Paths per area: the former path filters of each workflow (moved here when the workflows became reusable, TASK 015-E).
COMMON = ["shared/**", ".gitattributes"]
AREA_PATHS = {
    "shared": COMMON + ["apps/**", "docs/DESIGN.md", "scripts/reference-sweep.py", "scripts/check-shared-resources.py",
                        ".github/workflows/shared.yml"],
    "apple": COMMON + ["apps/macos/**", "apps/ios/**", "design/assets/fonts/**", "scripts/build-macos-app.sh",
                       "scripts/test-ios-ui.sh", "scripts/sync-shared.sh", ".github/workflows/apple.yml"],
    "android": COMMON + ["apps/android/**", "design/assets/fonts/**", "scripts/ci-android.sh",
                         "scripts/ci-android-emulator.sh", "scripts/ci-gradle-warmup.sh", "scripts/ci-gradle-init.gradle", "scripts/test-android.sh",
                         "scripts/android-env.sh", ".github/workflows/android.yml"],
    "linux": COMMON + ["tools/linux-env/**", "tools/linux-smoke/**", "apps/linux/**", "design/assets/fonts/**",
                       "apps/macos/Tests/MetroPocketUITests/Golden/mochi-v2-cells.json", "scripts/xwd2png.py",
                       "scripts/linux-env.sh", "scripts/test-linux-app.sh", ".github/workflows/linux.yml"],
    "windows": COMMON + ["apps/windows/**", "design/assets/fonts/**",
                         "apps/macos/Tests/MetroPocketUITests/Golden/mochi-v2-cells.json", ".github/workflows/windows.yml"],
    "demo": ["docs/demo/**", "docs/evidence/**", "docs/review/windows/screenshots/**", "docs/review/linux/screenshots/**",
             "apps/macos/snapshots/**", "apps/ios/screenshots/**", "design/screenshots/**", "design/assets/fonts/**",
             "scripts/build-pages.py", "scripts/test-demo-page.sh", ".github/workflows/demo-page.yml",
             ".github/workflows/pages.yml"],
}
AREAS = list(AREA_PATHS)                                                   # gate order; secrets is always on
EVERYTHING = ["shared/**", ".gitattributes", "scripts/ci-changes.py", "scripts/ci-artifact-info.py", ".github/workflows/ci.yml"]


def glob_re(pattern):
    rx, i = "", 0
    while i < len(pattern):
        if pattern.startswith("**", i):
            rx += ".*"; i += 2
            if pattern.startswith("/", i):
                rx = rx[:-2] + "(?:.*/)?"; i += 1
        elif pattern[i] == "*":
            rx += "[^/]*"; i += 1
        elif pattern[i] == "?":
            rx += "[^/]"; i += 1
        else:
            rx += re.escape(pattern[i]); i += 1
    return re.compile("^" + rx + "$")


def matches(path, patterns):
    return any(glob_re(p).match(path) for p in patterns)


def decide(files, rules):
    if any(matches(f, EVERYTHING) for f in files):
        return {a: True for a in AREAS}
    return {a: any(matches(f, rules[a]) for f in files) for a in AREAS}


def rules():
    return AREA_PATHS


def self_test():
    r = rules()
    cases = [
        (["apps/android/app/src/main/kotlin/X.kt"], {"android", "shared"}),
        (["apps/linux/src/main.c"], {"linux", "shared"}),
        (["apps/macos/Sources/A.swift"], {"apple", "shared"}),
        (["apps/windows/MetroPocket/App.xaml.cs"], {"windows", "shared"}),
        (["shared/translations/strings.json"], set(AREAS)),
        ([".github/workflows/ci.yml"], set(AREAS)),
        (["scripts/ci-changes.py"], set(AREAS)),
        ([".github/workflows/android.yml"], {"android"}),
        (["docs/demo/index.html"], {"demo"}),
        (["docs/review/linux/screenshots/mochi-IDLE.png"], {"demo"}),
        (["design/assets/fonts/x.ttf"], {"apple", "android", "linux", "windows", "demo"}),
        ([".github/workflows/pages.yml"], {"demo"}),
        (["scripts/test-linux-app.sh"], {"linux"}),
        (["scripts/ci-gradle-warmup.sh"], {"android"}),
        (["README.md"], set()),
        (["docs/ROADMAP.md"], set()),
    ]
    fails = 0
    for files, want in cases:
        got = {a for a, v in decide(files, r).items() if v}
        ok = got == want
        fails += not ok
        print(("PASS  " if ok else "FAIL  ") + f"{files[0]} -> {sorted(got)}" + ("" if ok else f" (expected {sorted(want)})"))
    # glob semantics: * stays inside one folder, ** crosses folders
    g = [(glob_re("docs/*.md").match("docs/a/b.md") is None, "* does not cross /"),
         (glob_re("apps/**").match("apps/a/b/c.kt") is not None, "** crosses /"),
         (glob_re("docs/evidence/**").match("docs/evidence/linux/x.png") is not None, "folder/** matches files below")]
    for ok, what in g:
        fails += not ok
        print(("PASS  " if ok else "FAIL  ") + "glob: " + what)
    print(f"{len(cases) + len(g) - fails} passed, {fails} failed")
    return fails == 0


def main(argv):
    if "--self-test" in argv:
        return 0 if self_test() else 1
    if "--all" in argv:
        need, files = {a: True for a in AREAS}, ["(all areas)"]
    else:
        base, head = argv[argv.index("--base") + 1], argv[argv.index("--head") + 1]
        files = subprocess.run(["git", "diff", "--name-only", f"{base}...{head}"], cwd=ROOT, check=True,
                               capture_output=True, text=True).stdout.split()
        need = decide(files, rules())
    print(f"changed files: {len(files)}", file=sys.stderr)
    for f in files[:200]:
        print(f"  {f}", file=sys.stderr)
    for a in AREAS:
        print(f"{a}={'true' if need[a] else 'false'}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
