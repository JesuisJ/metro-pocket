# Métro Pocket — Test Report

These are verification results from commands that were actually run. A test that was not run is never reported as passed.
Status terms: **Not started / Implemented / Built / Run verified**. A CI success is not proof that the GUI actually runs.

## Platform status

| OS | Implementation | Build | Run | Real API |
|---|---|---|---|---|
| macOS | Not started | Not verified (SwiftUI CLT probe OK) | Not verified | Not verified |
| iOS | Not started | Not verified | Not verified | Not verified |
| Android | Not started | Not verified | Not verified | Not verified |
| Linux | Not started | Not verified | Not verified | Not verified |
| Windows | Not started | Not verified | Not verified | Not verified |

## 2026-11-26 — TASK 002: toolchain check (not app code)

Environment: MacBook Pro 2020, Intel x86_64, macOS 26.2 (25C56), Command Line Tools 26.2, Swift 6.2.3. Xcode not installed.
These were throwaway probes run outside the repository (in a temporary folder). They are not part of the app.

| # | Check | Command | Result |
|---|---|---|---|
| 1 | Build a minimal SwiftUI `App` with CLT only | `swift build` (SwiftPM executable target, macOS 14) | ✅ Build complete (113.78 s) |
| 2 | Run it | `./.build/debug/Probe` (quits itself after 2 s) | ✅ exit 0. The window was **not visually confirmed** (no screenshot) |
| 3 | Unit tests, default | `swift test` with `import Testing` / `import XCTest` | ❌ `no such module 'Testing'` / `no such module 'XCTest'` |
| 4 | Unit tests, explicit CLT framework path | `swift test -Xswiftc -F -Xswiftc $F -Xlinker -F -Xlinker $F -Xlinker -rpath -Xlinker $F -Xlinker -rpath -Xlinker $L`<br>`F=/Library/Developer/CommandLineTools/Library/Developer/Frameworks`<br>`L=/Library/Developer/CommandLineTools/Library/Developer/usr/lib` | ✅ Swift Testing: 1 test passed. XCTest was not retried with these flags |
| 5 | GitHub CLI | `brew install gh` → `gh --version` | ✅ gh 2.106.0 (built from source by Homebrew) |
| 6 | GitHub auth | `gh auth status` | ⏳ Not logged in (needs the user) |

Conclusions:
- A macOS SwiftUI prototype can be built and launched without Xcode, as a SwiftPM executable.
- Without Xcode there is no `.app` bundle tooling, no asset catalogs, no code signing and no iOS simulator. A bundle would have to be assembled by hand. Not tried yet.
- Domain logic can be unit-tested with Swift Testing using the flags above.

## 2026-11-26 — TASK 003: Xcode, GitHub and publish checks

| # | Check | Command | Result |
|---|---|---|---|
| 1 | GitHub auth | `gh auth status` | ✅ Logged in (keyring). Scopes: gist, read:org, repo, workflow |
| 2 | `gh` resolution | `which -a gh`, `zsh -l -i -c 'whence -a gh'` | ✅ Only `/usr/local/bin/gh`, no alias or function. The user's original error text was not available, so the cause is not confirmed |
| 3 | Xcode location | `mdfind` bundle id | ⚠️ `~/Downloads/Xcode.app` (not `/Applications`) |
| 4 | Xcode version / arch | `DEVELOPER_DIR=… xcodebuild -version`, `lipo -archs` | ✅ Xcode 26.2 (17C52), Universal (x86_64 arm64) |
| 5 | Signature | `spctl -a -vv` | ✅ accepted, source=Apple System |
| 6 | License / first launch | `xcodebuild -license check`, `-checkFirstLaunchStatus` | ✅ exit 0 / exit 0 |
| 7 | Active developer dir | `xcode-select -p` | ⚠️ Still `/Library/Developer/CommandLineTools`. Switching needs `sudo` (pending approval) |
| 8 | SDKs | `xcodebuild -showsdks` | ✅ macOS 26.2, iOS 26.2, iOS Simulator 26.2 (plus tvOS, watchOS, visionOS, DriverKit) |
| 9 | Simulator runtimes | `xcrun simctl list runtimes`, `simctl runtime list` | ❌ none installed (0 disk images). The iOS runtime must be downloaded |
| 10 | Disk | `df -h /System/Volumes/Data` | 103 GiB free (89 % used). Xcode.app 4.8 GB, the .xip 2.7 GB is still in Downloads |
| 11 | Commit identity | `git log --format` | ✅ author and committer are `…@users.noreply.github.com` |
| 12 | Secret / PII scan (all history) | `git log --all -p` + grep for key/token/private-key patterns, personal mail domains, local paths, the global git email | ✅ 0 matches. Only identity: noreply address and the public GitHub handle |
| 14 | Public repo | `gh repo create --public --push`, `gh repo view` | ✅ https://github.com/JesuisJ/metro-pocket, PUBLIC, main, license=mit, local HEAD == origin/main (293742c) |
| 13 | PRIM API real request | — | ⏳ Not run (no API key) |
