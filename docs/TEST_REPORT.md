# Métro Pocket — Test Report

These are verification results from commands that were actually run. A test that was not run is never reported as passed.
Status terms: **Not started / Implemented / Built / Run verified**. A CI success is not proof that the GUI actually runs.

## Platform status

| OS | Implementation | Build | Run | Real API |
|---|---|---|---|---|
| macOS | Implemented (DEMO data) | Built (`swift build`, release `.app`) | Run verified. **PO review passed (8/8), approved 2026-11-27** | Not verified (PRIM on hold) |
| iOS | Implemented (DEMO data) | Built for the iOS Simulator (Xcode 26.2, iOS 26.2 SDK) | **Simulator** run + XCUITest verified (iPhone 17 Pro, iPhone 16e, iOS 26.3.1 runtime). Real iPhone: not tested. PO review: waiting | Not verified |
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

## 2026-11-26 — TASK 003-B: Xcode / iOS simulator

| # | Check | Command | Result |
|---|---|---|---|
| 1 | Xcode path / link | `xcode-select -p` | ✅ `/Applications/Xcode.app/Contents/Developer` (user moved Xcode and switched xcode-select) |
| 2 | Version / license / first launch | `xcodebuild -version`, `-license check`, `-checkFirstLaunchStatus` | ✅ Xcode 26.2 (17C52), exit 0, exit 0 |
| 3 | `.xip` installer | `mdfind -name Xcode_26.2_Universal.xip` | ⚠️ Not found anywhere (also not in Trash). Claude did not delete it |
| 4 | iOS runtime download | `xcodebuild -downloadPlatform iOS -architectureVariant universal` | ✅ iOS 26.3.1 (23D8133) Universal, 9.7 GB, about 15 min (22:31–22:46), exit 0 |
| 5 | Runtime / devices | `xcrun simctl runtime list`, `simctl list devices available` | ✅ Ready. iPhone 17 Pro, iPhone Air, iPad mini (A17 Pro) created automatically |
| 6 | Boot iPhone 17 Pro | `simctl boot`, `simctl bootstatus -b`, `simctl io screenshot` | ⚠️ **Not verified.** The state became `Booted`, but `bootstatus` printed `Data Migration Failed`. After about 7.5 min the screen was still the Apple logo. Shut down afterwards |
| 7 | Disk after install | `df -h /System/Volumes/Data` | 95 GiB free (90 % used) |

## 2026-11-26 — TASK 004: design prototypes (HTML, design review only)

| # | Check | Command | Result |
|---|---|---|---|
| 1 | Render 3 concepts × 3 screens, mobile 390×844 and desktop 1280×800 | `sh design/tests/run.sh shots` (headless Chrome, temp profile) | ✅ 19 screenshots in `design/screenshots/`, inspected visually |
| 2 | JS errors on load | headless `--dump-dom` + stderr grep | ✅ none |
| 3 | Interaction tests | `sh design/tests/run.sh` | ✅ **73 PASS / 0 FAIL** (after fixes; the first run had 3 FAIL, see DESIGN_REVIEW) |
| 4 | Horizontal overflow at 390 px | scrollWidth check in the tests (27 combinations) | ✅ none |
| 5 | Contrast | WCAG formula | Primary/LCD 6.6:1 ✅. Pixel Secondary/LCD 3.3:1 ❌ for body text (decoration only) |
| 6 | Manual check in a real desktop browser window | — | ⏳ Left to the PO review (opened `design/index.html` in the default browser) |

## 2026-11-26 — TASK 005: GitHub Project, iOS simulator retry, Concept D

### GitHub Project
| # | Check | Command | Result |
|---|---|---|---|
| 1 | Token scope | `gh auth status` | ✅ `project` scope present |
| 2 | Board | `gh project create`, `gh project link` | ✅ https://github.com/users/JesuisJ/projects/1 "Métro Pocket Development", linked to JesuisJ/metro-pocket |
| 3 | Fields | GraphQL `updateProjectV2Field`, `gh project field-create` | ✅ Status = Todo / In Progress / Blocked / Done. Priority P0–P2. Platform macOS…Windows/Shared/General |
| 4 | Items | `gh project item-add` + `item-edit` | ✅ 24 issues (23 existing + #24 Concept D), no duplicates. Initial status: Done 8 / In Progress 3 / Blocked 3 / Todo 10 |

### iOS simulator retry (non-destructive only)
| # | Check | Result |
|---|---|---|
| 1 | Logs | `CoreSimulator.log` shows repeated `SimError 402` for the **Apple Vision Pro** device type (unrelated to iPhone). No crash reports for the iPhone device |
| 2 | Compatibility | Xcode 26.2 ships the iOS 26.2 simulator SDK. The installed runtime is iOS 26.3.1 (newer). Booting works (below). Building against 26.2 SDK onto a 26.3.1 runtime is **not yet tested** |
| 3 | Reboot (device was cleanly shut down) | `simctl boot` → `bootstatus`: "Device already booted". `launchctl list` in the device shows `com.apple.SpringBoard` and `backboardd` running |
| 4 | Home screen | ✅ `simctl io screenshot` at 23:29 shows the iOS home screen. Evidence: `docs/evidence/ios-simulator-home-2026-11-26.png` |
| 5 | Simulator.app | `open -a Simulator` failed (name not found). `open /Applications/Xcode.app/Contents/Developer/Applications/Simulator.app` → process running ✅. Quit and shut down afterwards |
| 6 | Erase / delete / extra downloads | Not done (needs PO approval) |
Conclusion: the first boot's `Data Migration Failed` did not repeat. The simulator now reaches the home screen.

### Concept D design prototype
| # | Check | Command | Result |
|---|---|---|---|
| 1 | All interaction tests, **network blocked** | `sh design/tests/run.sh` | ✅ **329 PASS / 0 FAIL** (A·B·C 73 kept + D 256) |
| 2 | First D run | same | ❌ 2 FAIL (location switch, save). Root cause: `data-view` on the preview frame was matched by the click handler. Fixed, then 329/329 |
| 3 | Widths | 320×640, 390×844, 430×932, 800×600, 1280×800 + compact 420 | ✅ no horizontal overflow, no clipped key text, nav present (automated) |
| 4 | Screenshots | `sh design/tests/run.sh shots` | ✅ 12 D screenshots + updated index, inspected visually |
| 5 | Fonts offline | OFL check + cmap glyph check + `document.fonts.check` with network blocked | ✅ Pixelify Sans and Press Start 2P load locally. All French accents present (`→`, `⌂` missing in pixel fonts, so not used there) |
| 6 | Mock data | tests | ✅ legs contiguous, total 34 min, recommended 00:07 = start − 5, 23:49 → 00:07 = 18 min |
| 7 | Not tested | — | Manual check in a real desktop browser window, real phones, screen readers, Windows/Linux font rendering, real API data |

## 2026-11-27 — TASK 005-B: final design fixes, push gate

| # | Check | Command | Result |
|---|---|---|---|
| 1 | Full suite, network blocked | `sh design/tests/run.sh` | ✅ **343 PASS / 0 FAIL** (329 kept + 14 new) |
| 2 | First run after changes | same | ❌ 1 FAIL. The test matched "Attrapable" inside the new rule sentence. Narrowed to the badge, then 343/343 |
| 3 | New tests | — | separate margins (5 vs 2), catchStatus boundaries (5 ok / 4 tight / 3 = walk tight / 2 too late), IDLE shows Juste/Tight, READY Attrapable, rule text, +1 legend shown before midnight and hidden after, hardware EN "BY"/"END" and FR "AV", bottom nav inside viewport at 320/390/430 |
| 4 | Regression found by screenshot | visual | 390 px bottom nav pushed off-screen (sticky broken by `overflow-x:auto`). Fixed and covered by test #3 |
| 5 | Secret scan script | `sh scripts/secret-scan.sh` | ✅ CLEAN on the repo. **Negative control:** a planted fake `api_key` in a staged file → `FAILED`, exit 1. Removed → CLEAN |
| 6 | Earlier false positive | — | `github.com/users/...` no longer matches (path check is now case-sensitive `/Users/`) |

## 2026-11-27 — TASK 006: macOS native MVP (Swift + SwiftUI, DEMO data)

Environment: Intel MacBook Pro 2020, macOS 26.2, Xcode 26.2, Swift 6.2.3 (`swift-tools-version:6.0`, Swift 5 language mode), macOS 14+ target.
Three kinds of evidence are kept apart:
- **Unit tests**: `swift test` (Swift Testing).
- **Offscreen renders**: the SwiftUI views hosted in an `NSHostingView` inside a hidden window, saved with `cacheDisplay`. Not `ImageRenderer` (it cannot draw AppKit-backed text fields). **Not a screenshot of the running app.**
- **Real app run**: `MetroPocket.app` started with `open`. The app drives itself through the same model calls as its buttons and saves PNGs of its own windows (`cacheDisplay`). No screen-recording permission is used, and **no mouse or keyboard input was sent**. Real clicking is left to the PO review.

| # | Check | Command | Result |
|---|---|---|---|
| 1 | Core build | `swift build --target MetroPocketCore` | ✅ |
| 2 | Core tests, first run | `swift test --filter MetroPocketCoreTests` | ❌ 11 issues: checkpoints at later "now" reused the fixture's single `fetchedAt` and were flagged stale. Contract fixed (a checkpoint may carry its own `fetchedAt`, absent = fresh). Then ✅ 53/53 |
| 3 | Full package build | `swift build` | ✅ (app, UI, snapshot tool) |
| 4 | UI tests, first run | `swift test` | ❌ the render checks compared colours after converting the bitmap to sRGB a second time. Fixed by comparing raw components. Then ✅ |
| 5 | **All Swift tests (final)** | `cd apps/macos && swift test` | ✅ **76 tests in 11 suites passed** (parameterised tests count once) |
| 6 | Existing HTML design tests | `sh design/tests/run.sh` | ✅ **343 PASS / 0 FAIL** (design files not changed) |
| 7 | `.app` bundle | `sh scripts/build-macos-app.sh` | ✅ `codesign --verify --strict` OK, adhoc, x86_64, 2.5 MB. First run ❌ "resource fork, Finder information… not allowed" → `xattr -cr` before signing |
| 8 | Launch real app + tour | `open -W -n MetroPocket.app --args --capture DIR --tour --pause` | ✅ exit 0, 11 window PNGs + `tour-log.json`: Home → Route → Settings → FR/EN → widths 480 / 800 / 1280 → Compact (280×415) → Expand |
| 9 | Resources come from inside the `.app` | build-folder resource bundles moved away during run 8; `lsof -p PID` | ✅ fonts opened from `MetroPocket.app/Contents/Resources/…`, app worked |
| 10 | No network | `lsof -nP -i -a -p PID` while running | ✅ no socket (exit 1). Static test: no `URLSession`/`URLRequest`/`http(s)://`/`WebKit` in app sources |
| 11 | Settings survive relaunch (real app) | run 1 `--save-check` (calls the Save action), run 2 plain launch | ✅ `defaults` showed `language=fr, useLocation=0, manualStation=Nation`; run 2 window showed French and "Nation → Maison". Test keys deleted afterwards |
| 12 | Offscreen renders | `swift run MetroPocketSnapshots apps/macos/snapshots/offscreen` | ✅ 26 PNGs, inspected visually |

What the tests cover:
- **Rules:** Mochi boundaries 31/30/10/9/0/−1 min, route left → MISSED (only if confirmed last, otherwise UNKNOWN), recommended departure = route start − 5 without counting the first walk twice, catch badge 5/4/3/2 min with a 3-min walk (separate 2-min margin), journey validation (impossible transfer), every checkpoint of the 10 fixtures, the running clock (state always agrees with the countdown).
- **Time:** midnight crossing (23:49 → 00:07 = 18 min), whole minutes rounded toward −∞, Paris display whatever the input offset, `+1` rule, service day until 04:00, DST spring (26 real minutes, not 86) and autumn (arrival 02:15 after departure 02:50, 25 min, repeated 02:25 departures).
- **Data:** 10 fixtures validate against `journey.schema.json` (with a negative control), decode, are DEMO, are identical to the bundled copies, contain no address. Provider factory, PRIM stub never answers, Mock search/location not faked.
- **FR/EN:** same keys, no empty value, same placeholders, accents, plural transfers, margin texts match the rules.
- **Settings:** save → new store instance (relaunch), unsaved edits are not applied, session-only language override is not saved.
- **UI:** Mochi port equals the prototype **cell by cell** (golden exported from `mochi-v2.js` with Node), 6 states look different, frame periods; fonts bundled with OFL, every pixel-font string has all glyphs, **no ligature** ("Vérifie", "fictives"); layout breakpoints; all 6 states × 3 screens × FR/EN × 480/800/1280 render with shell, ink and LCD colours; Compact is 280 pt; Mochi pixels at 2× use only palette colours (no blur).

Bugs found by looking at the renders and fixed:
- Pixel font ligature: "Vérifie" was drawn "VériFie" (same class as the prototype's "fictives" → "Actives"). Ligatures turned off in the font descriptor + regression test.
- Switch and catch badge: SwiftUI's continuous capsule with a stroke showed flat stubs on the sides → circular corners.
- Wide layout: the two home cards had different heights → equal heights like the prototype.
- Duplicated `name 2.ttf` font files appeared after the sync script deleted and recreated the folder on the synced Desktop. Removed; the script now overwrites in place; tests fail on stray files.

Not tested / not done:
- Physical mouse clicks, keyboard shortcuts typed by a person, real window dragging (PO review).
- VoiceOver, other Macs, Apple Silicon, notarized distribution.
- Real transit data (PRIM on hold). Address search and location are not connected (shown as such).

## 2026-11-27 — TASK 007: macOS approval

PO review of the real macOS app, done by the PO (not by Claude), reported in the TASK 007 instruction. All 8 items passed, no change requested:
home design / Mochi / fonts · Home ↔ Route ↔ Settings · window resizing and responsive layout · Compact Mode and back · FR/EN · test address saved and restored after relaunch · Démo menu Mochi states · countdown and animation.
Not part of the approval (not checked by anyone): VoiceOver, the system "Reduce motion" setting, other Macs / Apple Silicon, notarized distribution, real transit data.

## 2026-11-27 — TASK 007: iOS native MVP (Swift + SwiftUI, DEMO data)

Environment: Xcode 26.2 (17C52), iOS SDK 26.2 (device + simulator), simulator runtime iOS 26.3.1 (23D8133), Intel x86_64, 88 GiB free.
Evidence kinds: **simulator screenshots** (`simctl io screenshot` or XCUITest `XCUIScreen` screenshots, i.e. the real app running on the iOS Simulator) — different from the macOS offscreen renders. **Nothing was run on a real iPhone.**

| # | Check | Command | Result |
|---|---|---|---|
| 1 | SDK 26.2 ↔ runtime 26.3.1 compatibility | minimal SwiftUI app built with `swiftc -sdk iphonesimulator`, installed and launched with `simctl` | ✅ ran and showed its text (screenshot). `bootstatus` printed "Data Migration Failed" again, but the device booted and ran apps. Probe uninstalled |
| 2 | Shared UI after the CoreText refactor (macOS) | `swift test`, re-render, byte compare | ✅ 76/76, all 26 macOS renders byte-identical |
| 3 | iOS build, first try | `xcodebuild … -derivedDataPath apps/ios/build` | ❌ Swift compiled, but CodeSign failed: "resource fork, Finder information…". Cause: the repository is on the **iCloud-synced Desktop** (`com.apple.icloud.desktop`, file-provider xattrs). Fix: build in the default DerivedData. The same cause most likely explains the TASK 006 "name 2.ttf" duplicates |
| 4 | iOS build + install + launch | `sh scripts/build-ios-sim.sh` | ✅ launched on iPhone 17 Pro, DEMO clock running |
| 5 | XCUITest, first run | `sh scripts/test-ios-ui.sh` | ❌ 1/4. Test-code bugs: the location switch is a *switch* element, not a button; a scenario button behind the bottom tab bar still reported `isHittable`, so the tap hit the tab. Fixed the helpers |
| 6 | **XCUITest (final)** | `sh scripts/test-ios-ui.sh` | ✅ **4/4 passed** (tabs + language + route + gear, all 6 Mochi states and DST autumn by tapping the Demo tools, settings typed → saved → app terminated → relaunched → restored, keyboard does not cover the field and Return dismisses it) |
| 7 | Small screen + large text | iPhone 16e (390 pt, smallest installed) with `simctl ui content_size extra-extra-extra-large`, restored to `large` after | ✅ after fix: route times were truncated to "00:…" at large text → time column now scales |
| 8 | Animation | 6 screenshots in a row, Mochi crop hashed | ✅ 2 different frames (READY: smile / flat mouth, 1 px hop) |
| 9 | Countdown | screenshots 62 s apart, running clock | ✅ 17 → 16 min |
| 10 | No network | `lsof -nP -i -a -p <app pid>` (simulator apps are host processes) | ✅ no socket |
| 11 | Crashes | `~/Library/Logs/DiagnosticReports` | ✅ none for the app |
| 12 | macOS regression | `swift test` | ✅ **77 passed** (76 + `SettingsStore.reset()` test). Re-renders: only the 3 Settings images changed (new "this device" text) |
| 13 | macOS app still launches | `build-macos-app.sh` + `open --capture` | ✅ exit 0 |
| 14 | HTML design tests | `sh design/tests/run.sh` | ✅ **343 PASS / 0 FAIL** |

Bugs found on the simulator screenshots and fixed: "(DEMO)" in the pixel font looked like "{DEMO}" (title shortened, the DEMO chip stays); "stored only on this **Mac**" shown on iPhone (→ "this device", both apps); tab bar floating above the keyboard (hidden while the keyboard is up); address placeholder cut off (Search button wraps under the field like the prototype); route times truncated at large Dynamic Type.

Not tested: real iPhone, iPhone SE / 375 pt or smaller (no such simulator installed; creating one needs approval), VoiceOver, landscape (portrait only), iPad (iPhone only), Dynamic Type changed while the app is running (checked at launch only).

## 2026-11-30 — TASK 007-B: iOS final review (PO feedback: address Search button)

PO finding: in Settings, after typing the home address, the **Search** button could not be pressed.

**Cause:** this was not a crash or an event bug. The button was **disabled on purpose** (`Button {}.disabled(true)` in `SettingsView.swift`), like the approved prototype (`concept-d.js`: `<button disabled>`, HTML test "D address search honestly disabled"). Address search needs a geocoding API, and no API is connected (DEMO; PRIM on hold). The UI was the problem: on iPhone the disabled button only looked a little faded, its explanation was merged into the end of another sentence, and `.help` tooltips do not exist on iOS. So it looked like a broken button.

**Fix (shared UI, so macOS too):**
- Button label "Rechercher" → "Recherche indisponible" / "Search unavailable", new `UnavailableButtonStyle` (dashed muted outline, muted text). It stays disabled, with an accessibility hint.
- New FR/EN note under the field: "La recherche d’adresse n’est pas encore connectée (DEMO). Saisis l’adresse à la main, puis enregistre." / "Address search is not connected yet (DEMO). Type the address yourself, then save."
- "Stored only on this device" is now its own line.
- New strings `searchUnavailable`, `searchHow` in `shared/translations/strings.json`. `searchOff` is kept (the prototype and its HTML test still use it).
- Manual entry + Save were not changed. They are re-verified below.

| # | Check | Command | Result |
|---|---|---|---|
| 1 | Swift tests (macOS + shared) | `swift test` | ✅ **78 passed** (77 + new `unavailableSearchIsExplained`) |
| 2 | **XCUITest** | `sh scripts/test-ios-ui.sh` | ✅ **5/5 passed**. New `testAllDemoSituations` covers the 8 situation scenarios. Together with the 6 Mochi states this covers all 14 Demo entries, which use all 10 fixtures. Each scenario is checked for bubble, countdown or "--", reason text and DEMO badge. The settings test now also checks that Search is disabled and labelled "Recherche indisponible", and that the note is shown. It then types an address, saves, relaunches the app and checks the address is restored |
| 3 | Before / after | `simctl io screenshot` | `apps/ios/screenshots/review/before-search-{fr,en}.png` → `after-search-{fr,en}.png` |
| 4 | Narrowest phone + largest text | iPhone 16e, `content_size extra-extra-extra-large` (restored to `large`) | ✅ "Recherche indisponible" fits, nothing is cut. Only the placeholder ends with "…", as before |
| 5 | Countdown / animation | screenshots 0 s, 0.4 s, 62 s (clock running) | ✅ 17 → 16 min, Mochi and train frames differ |
| 6 | Screenshot review | 22 XCUITest images inspected by eye | ✅ no clipping, DEMO badge on every screen, UNKNOWN/MISSED show no time |
| 7 | No network / crash | `lsof` on the app pid, DiagnosticReports | ✅ 0 sockets, 0 crash reports |
| 8 | macOS renders | `swift run MetroPocketSnapshots` + byte compare | ✅ 23/26 byte-identical. Only the 3 Settings images changed (expected), inspected and updated |
| 9 | macOS `.app` | `sh scripts/build-macos-app.sh` ×3 + launch | ❌→✅ The first run hit "resource fork, Finder information… not allowed" intermittently. iCloud re-adds file attributes between `xattr -c` and `codesign`. Fix: the script now assembles and signs in a temp folder outside the Desktop, then copies the app with `ditto --noextattr`. After the fix: 3/3 exit 0, `codesign -v` OK, the app launches |
| 10 | HTML design tests | `sh design/tests/run.sh` | ✅ **343 PASS / 0 FAIL** (prototype not changed) |

Automated checks only (Claude). The PO's own review of the iOS app is still pending, so #14 stays In Progress.
Not tested: real iPhone, 375 pt iPhone SE (no simulator, needs approval), VoiceOver, landscape, iPad.

## 2026-12-04/05 — TASK 007-C: "the app keeps crashing after saving the address" (PO report)

PO path: save a home address → Home → go back into the app → it "bounces" repeatedly.

**Cause (from the simulator logs, not guessed):**
- Métro Pocket itself never crashed. The real app (pid 32031) started at 10:14 on 2026-12-04 and kept running. No crash report exists for it in `~/Library/Logs/DiagnosticReports`, and the simulator log has no exit for it.
- What exited at 10:18:00 and 10:18:34 was **`MetroPocketiOSUITests-Runner`** (`…ios.uitests.xctrunner`). This is the XCUITest runner app that `scripts/test-ios-ui.sh` installs on the simulator. It sat on the iPhone home screen right next to the real app, labelled "MetroPocketiO…", **with the same blank placeholder icon** (the app had no icon yet).
- Opened by hand, the runner shows nothing and returns to the home screen. That looks exactly like a crash.
- In TASK 007 the runner was removed by hand. In TASK 007-B the test script ran again and left it installed. The address and the saved settings were not involved.

**Why the automated tests did not find it:**
- The tests run *inside* that runner, so the runner is always present while they run. The problem only appears after the run, on the home screen, for a person.
- No test opened the app from the iPhone home screen. All tests started it with `XCUIApplication.launch()`.
- `test-ios-ui.sh` also returned grep's exit code, not xcodebuild's, so a failing run could still exit 0.

**Fix:**
- `scripts/test-ios-ui.sh`:
  - Uninstalls the runner after every run, and fails if it is still installed. This removes only the test tool, never the app or its data.
  - Returns xcodebuild's exit code.
  - Boots the simulator and waits before testing.
- The iOS app now has an icon: the approved Mochi v2 sprite (IDLE) on LCD green. It is generated by `scripts/make-ios-app-icon.py` from the golden cell file and stored in `apps/ios/MetroPocketiOS/Assets.xcassets`. The app can no longer be confused with a blank placeholder icon.
- The runner was removed from the PO's iPhone 17 Pro simulator. The new build was installed **without** `--reset`. The saved address is kept (length checked before and after; the value is not printed).
- Not done, as instructed: no simulator reset, no app data deletion, no tool reinstall.

| # | Check | How | Result |
|---|---|---|---|
| 1 | Reproduce | `simctl launch` of the runner on the PO's simulator | ✅ reproduced: blank, back to the home screen. Two identical blank icons side by side (screenshot inspected; the file was in the scratch folder and was lost in a Mac restart) |
| 2 | Real app, PO data, background → re-enter | `simctl` ×5 (open another app, reopen Métro Pocket) | ✅ same pid all 5 times (no crash, no relaunch) |
| 3 | Real app, PO data, full quit → relaunch | `simctl terminate` + `launch` ×5 | ✅ 5/5 alive. Every exit in the log is one of these force-quits. Address length kept |
| 4 | **Regression XCUITest** `testSavedAddressSurvivesHomeScreenReentryAndRelaunch` | Type a fictional address, Save, in-app Home tab. Then ×5: iPhone Home button → tap the "Métro Pocket" icon on SpringBoard. Then ×5: quit → tap the icon (no launch arguments). The address is checked after each step | ✅ passed (129 s). First version failed because of the test code: an extra Home press after quitting moved SpringBoard away from the icon. Fixed |
| 5 | Full XCUITest suite | `sh scripts/test-ios-ui.sh "iPhone 16e"` (16e so the PO's saved data on the 17 Pro is not reset) | ✅ **6/6 passed**, script exit 0, "runner removed from iPhone 16e". Two earlier attempts did not start (runner timed out waiting for accessibility on a half-booted simulator) → boot wait added |
| 6 | Swift tests | `swift test` | ✅ 78 passed |
| 7 | HTML design tests | `sh design/tests/run.sh` | ✅ 343 PASS / 0 FAIL |
| 8 | macOS app | `build-macos-app.sh` + launch | ✅ exit 0, launches |
| 9 | Crash logs / network | DiagnosticReports, `lsof` | ✅ 0 crash reports, 0 sockets |
| 10 | Runner left on the PO's simulator | `simctl listapps` | ✅ none |

Screenshots: `apps/ios/screenshots/review/crash-after-home-screen-icon.png` (Mochi icon), `crash-after-reentry-relaunch.png`.
Not covered: real iPhone. The runner will appear again if someone runs the tests from Xcode itself (not the script). It is then a separate, clearly different icon.

**Secret scan before this push:**
- First run: `HIT: local identity value (25 line(s))`, exit 1. The push was stopped.
- Investigation (values not printed): 0 hits in the staged changes. All 25 hits were `Author:` header lines of existing commits.
- They matched the global `git user.email`, which is now the GitHub noreply address (changed outside this task). That address is the identity CLAUDE.md requires.
- **False positive.** Fix: check 5 skips a value only if it is a `@users.noreply.github.com` address. Username and hostname are still checked, and check 6 still requires noreply commit identities.
- Re-run: `SECRET SCAN: CLEAN`, exit 0.

## 2026-12-05 — TASK 008-B: iOS approval

PO review of the iOS app on the simulator, done by the PO (not by Claude), reported in the TASK 008-B instruction. All items passed, no further feedback:
app icon · address save · re-entry from the home screen · full quit and relaunch · address-search notice · screen navigation · FR/EN · Demo tools · countdown · overall design.
**iOS DEMO MVP approved.** Not part of the approval (not verified): real iPhone, PRIM API, GPS / location, real address search, VoiceOver, iPhone SE 375 pt, landscape, iPad.

## 2026-12-05 — TASK 008-B: Android CLI environment (no Android Studio)

Details, sizes and reproduction steps: [ANDROID_ENV.md](ANDROID_ENV.md). Everything below was run on this Mac.

| Check | Command | Result |
|---|---|---|
| JDK integrity | `shasum -a 256` vs Adoptium checksum | ✅ match |
| cmdline-tools integrity | `shasum -a 1` vs Google repository2-3.xml | ✅ match |
| Gradle integrity | `shasum -a 256` vs services.gradle.org | ✅ match; also pinned in `gradle-wrapper.properties` |
| java | `java -version` | ✅ 17.0.21.1 (Temurin) |
| sdkmanager / Android CLI | `android --no-metrics --version` | ✅ 1.1.17123800 |
| SDK licence | `scripts/android-sdk-install.sh` run by the PO | ✅ PO read and accepted `android-sdk-license` (2026-12-05 17:21 UTC) |
| SDK packages | `source.properties` | ✅ platform-tools 37.0.3, build-tools 36.0.0, platforms 37.0 + 37.1, emulator 37.3.10, sys-img android-36 default x86_64 rev 2 |
| Gradle Wrapper | `gradlew --version` | ✅ Gradle 9.6.1 on JVM 17.0.21.1, no second download (dist pre-seeded) |
| adb | `adb version`, `adb devices` | ✅ 1.0.41 / 37.0.3, `emulator-5554 device` |
| AVD (one) | `avdmanager list avd` | ✅ `metro_pocket_api36` only |
| Emulator boot | `sys.boot_completed` | ✅ 1 after 93 s; Android 16, API 36, x86_64, HVF acceleration |
| Smoke app build | `sh scripts/android-smoke.sh build` | ❌ first: Compose 1.13.0 requires compileSdk 37.1 → installed `platforms;android-37.1` → ✅ BUILD SUCCESSFUL, APK 9.6 MB, targetSdk 36 |
| Install + launch | `sh scripts/android-smoke.sh run` | ✅ `Status: ok`, cold start 6.1 s, process alive, activity resumed |
| UI renders | `adb exec-out screencap` | ✅ text + animated square (two frames differ); [screenshot](evidence/android/smoke-app-emulator.png) |
| Crashes | `adb logcat -b crash` | ✅ 0 lines |
| Analytics off | spool file count before/after `--no-metrics` commands | ✅ unchanged (4, created by the first runs before the flag was known). ⚠️ Later one `sdkmanager --version` (wrapper, no flag) added a 5th record — operator error, documented in ANDROID_ENV.md §3 |

Not verified: real Android phone, ARM images, Android Studio, instrumented (androidTest) tests, the Métro Pocket Android app itself (TASK 008-C).

## 2026-12-08 — TASK 008-C: Android native MVP (Kotlin + Jetpack Compose, DEMO data)

All rows were run on this Mac, emulator `metro_pocket_api36` (Android 16, API 36, x86_64). One command reproduces everything: `sh scripts/test-android.sh` (exit 0 only if every step passed; per-step log in `~/Library/Caches/metro-pocket/android/test-android.log`).

| Check | How | Result |
|---|---|---|
| Core logic (JVM) | `:core:test`, counts read from the JUnit XML | ✅ 65 run, 0 failures, 0 errors, 0 skipped (fixtures 10/10 + all checkpoints, 5/2 min margins, Mochi rules, midnight/DST, stale/missing data, settings store, FR/EN tables, Mochi sprite vs macOS golden, no-network scan) |
| Debug APK | `:app:assembleDebug` | ✅ exit 0, ~10 MB, targetSdk 36, minSdk 26, label "Métro Pocket" (`aapt2 dump badging`) |
| No network | `aapt2 dump permissions` | ✅ no `INTERNET` permission |
| Shared data | `unzip -p` vs `cmp` | ✅ 10 fixtures, strings, tokens, fonts + OFL byte-identical to `shared/` and `design/` (generated at build time, not copied in the repo) |
| Compose UI tests | `:app:connectedDebugAndroidTest`, gradle exit code + JUnit XML counts | ✅ 8 run, 0 failures (tabs, FR/EN, 6 Mochi states, all DEMO situations, search-disabled notice, save + relaunch, background ×5 + recreate ×2, DEMO clock, keyboard does not cover the field) |
| Test APK cleanup | `pm list packages` | ✅ no `.test` package left; exactly one launcher entry |
| Process kill | `am force-stop` ×5 + launcher start | ✅ new process each time, fictional address and FR language restored |
| Background | Home key + launcher ×5 | ✅ same process, app in front |
| Running clock | `uiautomator dump` 61 s apart | ✅ countdown 17 → 16 min, DEMO clock 23:49 → 23:50 |
| Animation | 2 screenshots 0.45 s apart | ✅ differ |
| Keyboard | on-screen keyboard forced on (AVD has a hardware keyboard), `mIsInputViewShown=true` | ✅ field above the keyboard, tabs hidden; setting restored to 0 |
| Font scale 1.3 | screenshot | ✅ no clipping; setting restored to 1.0 |
| Crashes | `adb logcat -b crash` | ✅ none for the app |
| macOS regression | `cd apps/macos && swift test` / `scripts/build-macos-app.sh` | ✅ 78 tests passed, exit 0 / build exit 0 |
| iOS regression | `scripts/build-ios-sim.sh "iPhone 16e"` | ✅ build + launch exit 0 (iPhone 17 Pro not touched) |

Problems found and fixed: first launch crashed (`IndexOutOfBoundsException`, Int overflow in the animation step → `AnimationClock` with `floorMod`, regression test). One UI test was flaky (1 of 3 runs: tab bar still hidden because the keyboard was open) → the test now closes the keyboard like a user; 5/5 runs passed, then the full run passed.

Screenshots: `docs/evidence/android/` (home/route/settings × fr/en, 6 Mochi states, keyboard, font 130 %).

Not verified: real Android phone, other screen sizes/AVDs, TalkBack with a real user, release signing, PRIM/real data.

## 2026-12-08 — TASK 008-D: Android launch fix and the 4 items the PO could not confirm

**Cause:** with the emulator off, `sh scripts/android-app.sh run` stopped at `adb wait-for-device` and waited forever without any message (reproduced: still waiting after 60 s). The emulator from the previous session had been closed normally; adb, AVD, environment and APK were fine.
**Fix:** `run` now boots the AVD itself (timeout 300 s, clear `ERROR:` if the emulator exits), builds the APK if missing, installs with `-r` (keeps data), and exits 0 only when the app process is alive and in front.

| Check | Result |
|---|---|
| `run` with the emulator off | ✅ exit 0 in 100 s, `OK: Métro Pocket is running on emulator-5554` |
| `run` with the emulator on | ✅ exit 0 in 10 s, saved settings unchanged (sha-256) |
| Address search notice | ✅ button disabled (`enabled=false`), "Recherche indisponible" + note shown, tapping changes nothing |
| Keyboard + Back | ✅ tap → on-screen keyboard; Back #1 closes it and stays on Settings (tabs back); Back #2 → Home; Back #3 → leaves the app; no crash |
| Address save | ✅ "Modifications non enregistrées." → Save → "Enregistré sur cet appareil." |
| Full stop + relaunch | ✅ `force-stop` (process gone) → launcher icon → new process, fictional address and FR kept |
| `sh scripts/test-android.sh` | ✅ **38/38 PASS, exit 0** (adds Back key checks and backup/restore of the PO's settings) |
| PO's saved settings | ✅ backed up before, restored after, sha-256 identical (values never printed or committed) |

Problems found during this task:
- The UI tests reset settings and uninstall the app, so the test script used to erase the PO's saved settings → it now backs them up and restores them.
- The first restore method (`adb exec-in run-as … cat >`) silently left the file unchanged; my first manual check "passed" only because the content was already identical. Re-tested against a different file → replaced by `push` + `run-as cp`, verified by hash.
- Intermittent UI failure "No compose hierarchies found" (2 of 8 tests, once, right after a cold boot) → tests now wait for the Compose screen after launch, background return and recreate; 3 full runs since: 8/8.
- Not tested: the "APK missing → build" path of `run` (the APK existed).

## 2026-12-09 — TASK 008-E: Android keyboard input (PO: "cannot type with the keyboard")

| Investigated | Finding |
|---|---|
| AVD hardware keyboard | `hw.keyboard=yes`, Android sees "AT Translated Set 2 keyboard" (alphabetic) |
| On-screen keyboard | hidden by Android because a hardware keyboard exists (`show_ime_with_hard_keyboard=0`) |
| AOSP keyboard language | English (US) only: long-press e gives "3", **no é** |
| App text field | standard Compose `BasicTextField`, no key handling that could block input; characters sent through the emulator's virtual keyboard device (`adb emu event text`) arrive in the field |
| Mac keyboard → emulator window | **not reproducible automatically** (sending real macOS key events needs a permission I did not request). macOS input source at the time: **Korean 2-Set** — likely to block or alter keys in the emulator window (unconfirmed) |

Fix (Android settings inside the emulator only, AVD file unchanged, details and before/after values in ANDROID_ENV.md §7): on-screen keyboard shown together with the hardware keyboard; AOSP keyboard French (AZERTY) + English. `scripts/android-app.sh run` applies and checks these values (verified from the original values: both messages printed, values set).

Real on-screen keyboard check (touch = mouse click on keys, not `adb input text`), fictional data only:

| Item | Result |
|---|---|
| Home address typed key by key | ✅ "Rue des pré" (é by long-press on e) |
| Add / delete characters | ✅ +s → "prés", ⌫ → "pré", +s → "prés" |
| French accent | ✅ é in address and station ("Opéra") |
| Starting station | ✅ location off → station field → "Opéra" |
| Close keyboard | ✅ ✓ key → keyboard hidden; Back → keyboard hidden, still on Settings |
| Save | ✅ "Saved on this device." |
| Relaunch | ✅ force-stop → launcher icon → new process, "Rue des prés" / "Opéra" kept |
| Screenshots | `evidence/android/settings-typed-accents-fr-keyboard.png`, `settings-accents-after-relaunch.png` |

Regression: `sh scripts/test-android.sh` **39/39 PASS, exit 0** (core 65, UI 8). Cold start 3.2–3.5 s ×3, warm (hot) start 0.34–0.62 s ×3. No crash. Analytics spool 0. The PO's saved settings were protected with an in-device copy (never on the Mac) and restored; sha-256 identical before/after.

Test-script problems found on the way (the app was fine): ESC does not close the on-screen keyboard (→ Back + wait); after a fresh install the injected text arrived slower than Save was tapped, saving "12 rue Exemple 94300 V" (→ wait until the full text is in the field); `check` returned success on failure (→ returns 1).

## 2026-12-09 — Android DEMO MVP: PO final approval

- The PO reviewed keyboard input on the emulator directly and confirmed it works; the Android DEMO MVP is approved (Issue #16 → Done).
- Evidence for the approval: TASK 008-C/D/E rows above (`sh scripts/test-android.sh` 39/39, exit 0; manual on-screen keyboard check; PO review of all 13 items).
- Still not verified (unchanged): real Android phone, other screen sizes/AVDs, TalkBack with a real user, release signing, real data (PRIM on hold), Mac physical keyboard with the Korean input source.
- Privacy cleanup: the approved backup file (`prefs-backup.xml`) is deleted (checked again 2026-12-09: file absent). The saved values were found only in the local Claude session transcript (4 places), not in the repository, its history or GitHub. Other local temp files that may show them are kept until the PO decides.

## 2026-12-10 — TASK 009-B: Linux development environment (Docker + Ubuntu 24.04 + GTK4 + VNC)

Not the Métro Pocket Linux MVP: only a minimal GTK4 check app (`tools/linux-smoke`). Details: `docs/LINUX_ENV.md`.

| Check | Command | Result |
|---|---|---|
| Image build | `docker build -t metro-pocket-linux:24.04 tools/linux-env` | exit 0, 123 s, 304 MB downloaded; later rebuilds 0 MB (cache) |
| Versions | `sh scripts/linux-env.sh versions` | Ubuntu 24.04.5 x86_64, gcc 13.3.0, CMake 3.28.3, GTK 4.14.5, GLib 2.80.0, json-glib 1.8.0, Valgrind 3.22.0, tzdata 2026f |
| Full automated suite | `sh scripts/test-linux.sh` | **34/34 PASS, exit 0** (cold start, Linux/ELF checks, ctest, ASan+UBSan, Valgrind, xdotool GUI, VNC GUI, quit + warm start, VNC/container security, clear error when stopped) |
| Sanitizer negative control | deliberate bugs compiled in the container | ASan heap-buffer-overflow, UBSan signed overflow, LeakSanitizer leak, Valgrind invalid write + 8 bytes definitely lost (exit 9): all detected |
| VNC path | `scripts/vnc-check.py` inside the suite | wrong password refused; password login; screen colours (228,226,214)/(184,201,154) match the app; VNC click → 1; VNC keys → `Gare de l'Est è` |
| Cold / warm start | suite steps 1, 5, 6 | cold 3.2–4.0 s (image present), warm (app only) under 1 s |
| Memory | `docker stats`, `ps` | container ~38 MiB (182 MiB right after a build) of its 3 GiB limit; Docker VM on the Mac ~7.0 GB after image builds (file cache), **1.6 GB VM / 2.5 GB all Docker processes after `docker desktop restart`** |
| GitHub Actions | run 48560051957 (`linux`, push of 32d3cf0, ubuntu-24.04 hosted runner) | **success in 65 s**, result seen with `gh run view`: log shows Ubuntu 24.04.5 x86_64, GTK 4.14.5, ctest 4/4 ok, ASan+UBSan, Valgrind, "GUI checks passed"; screenshot artifact checked (3 clicks, `Opéra Châtelet `) |

Found and fixed during the run: `$NAME…` parsed as a variable name by macOS `/bin/sh`; port 5900 taken by macOS Screen Sharing (Linux VNC moved to 5901); `pkill -x` never matched the 18-character process name (two app copies ran; binary renamed `mp-smoke`, single-window check added); GTK warnings (GL, D-Bus session, a11y bus); 24-bit xwd screenshots; json-glib accepts empty input (NULL root) and invalid `\u` escapes (now pinned by tests, to handle in TASK 009-C).

Not verified: the PO's own Screen Sharing session and Mac keyboard input (pending review), real Linux hardware/GPU/Wayland, a desktop with a window manager, accessibility (at-spi2 not in the image), arm64.

## 2026-12-10 — TASK 009-B: PO review round 1 → accent input and copy/paste fixed (Linux)

PO review: VNC connection, window, mouse, plain typing, animation, quit/relaunch OK; **typing French accents and copy/paste failed.**

| Root cause (measured) | Layer | Fix |
|---|---|---|
| Stock Xvfb keymap has no accented keysyms; x11vnc adds them while typing and GTK drops keys during the keymap change (same input failed once, then worked) | x11vnc + Xvfb | single-group keymap `tools/linux-env/xkb/symbols/metropocket` (US Mac + all French letters) loaded at start; test asserts 0 keysyms added while typing |
| Xvfb reset the keymap to US when its last X client disconnected (right after loading) | Xvfb | `-noreset` |
| Option arrives as Meta/Alt; x11vnc's standard keysym mode releases it to produce exactly "e" | VNC standard behaviour | second port 5902: Option → ISO_Level3_Shift, no modifier tweaking; port 5901 keeps the standard mode |
| x11vnc 0.9.16 creates its clipboard window only after a viewer has been connected 45 s; Linux→viewer only after 15 s (hard-coded) | x11vnc | `X11VNC_AVOID_WINDOWS=never`; 15 s rule documented |
| x11vnc serves the viewer's raw bytes for UTF-8 requests (Latin-1 "é" → GTK drops the paste) | x11vnc | `clipbridge` converts Latin-1 or keeps UTF-8 |
| GTK 4.14 serves STRING double-encoded (`Châtelet ç` → `ChÃ¢telet Ã§`), x11vnc only asks for STRING | GTK4 X11 | `clipbridge` takes over copies and serves STRING correctly |
| Test client: GTK ignores the first click on a new window under a pointer that never moved | GTK4 without WM (real mice move) | test client moves before clicking |

`sh scripts/test-linux.sh` → **47/47 PASS, exit 0** (new: both VNC ports, Option sequences, dead key, keymap-stable check, clipboard Latin-1/UTF-8 both directions, copy/paste inside Linux, bridge log without text, password file 0600 and never printed). VNC password replaced (the old one had been printed in the conversation); no command prints it any more.

GitHub Actions run 48578828621 (commit c9e5c07): **success** (~63 s), log checked: ctest 4/4, "GUI checks passed" with the new keymap and `-noreset`.

Not verified: the PO's real Mac keyboard through Screen Sharing after the fix (ABC / French input sources, ports 5901 and 5902), which keys and clipboard encoding Screen Sharing really sends (to be read from `keylog` and the bridge log during re-review), Korean input source.

## 2026-12-10 — TASK 009-B: PO re-review → conditional approval (Linux environment)

PO re-review on port 5902 (real Mac keyboard): English typing OK, é / ç / ü OK, ô failed or unconfirmed, copy/paste failed or unconfirmed. PO decision: conditional approval, no more VNC input work; open points documented in LINUX_ENV §9-2 (VNC-path limits vs. checks that need a real Linux PC).

Changes: single VNC server (Mac Option mode) on 127.0.0.1:5902; former 5901 switched off; key logging (`MP_KEYLOG`, `keylog`) and the clipboard-bridge log removed (bridge kept).

`sh scripts/test-linux.sh` → **45/45 PASS, exit 0** (new: 5901 closed, only 5902 published, no key/clipboard log; accents, clipboard both ways and Option sequences all through 5902).


## 2026-12-10 — TASK 009-C: Linux native MVP (C11 + GTK 4), Issue #25

Run on this Mac in the Docker container `metro-pocket-linux` (Ubuntu 24.04.5 x86_64, GTK 4.14.5, GLib 2.80.0, json-glib 1.8.0, gcc 13.3). Real GTK 4 app on Xvfb; clicks and keys are real X events (xdotool). Details: [LINUX_MVP.md](LINUX_MVP.md).

| # | Check | Command | Result |
|---|---|---|---|
| 1 | Core build + tests | `ctest` in the container (3 runs: Paris, `TZ=America/New_York`, `TZ=Asia/Seoul`) | ✅ 100% passed; 55 g_test cases, all 10 shared fixtures, 29 checkpoints |
| 2 | Strict JSON | in test-core | ✅ empty input, `"\uZZZZ"`, short `\u`, `\u0000`, lone/unpaired surrogates, control chars, bad numbers, trailing data, depth > 64 all rejected |
| 3 | Sanitizers (core) | ASan + UBSan, `detect_leaks=1` | ✅ no error, no leak (LeakSanitizer ran) |
| 4 | Valgrind (core) | `valgrind --leak-check=full --errors-for-leak-kinds=definite` | ✅ exit 0 |
| 5 | Full MVP suite | `sh scripts/test-linux-app.sh` | ✅ **94/94 PASS, exit 0, three consecutive runs on the final code** (300 s, 297 s, 282 s) |
| 6 | Environment regression | `sh scripts/test-linux.sh` | ✅ 46/46 PASS, exit 0 (45 from TASK 009-B + smoke build) |
| 7 | CI script, locally | `tools/linux-env/ci-app-check.sh` in a one-off container, same flags as the workflow | ✅ exit 0, 27 s |
| 8 | macOS regression | `cd apps/macos && swift test` | ✅ 78 tests passed |
| 9 | iOS regression | `sh scripts/build-ios-sim.sh "iPhone 16e"` | ✅ build + launch exit 0 |
| 10 | Android regression | `gradlew --offline :core:test --rerun` + `:app:assembleDebug` | ✅ 65 core tests re-run and passed, debug APK built (emulator UI suite not run: no Android file changed) |

What the 94 MVP checks cover:
- cold start 6.6–6.8 s, warm start 1.2–1.6 s, app window 0.7–1.0 s;
- ELF x86-64 linked to GTK 4, shared data copied;
- error exits: bad option/scenario → 2, missing data folder or fonts → 1, always `ERROR:`;
- every Home / Route / Settings element present;
- tab clicks, "See route", FR↔EN with immediate save;
- fictional address typed → unsaved → Save → file 0600 → relaunch restores it, and the test log never contains it;
- location switch shows the manual station field;
- countdown −1 within 61 s, tabs not rebuilt on the minute tick;
- Mochi shows exactly 2 frames in more than one cycle (capture timing verified);
- the simulated train moves, and `--no-animation` freezes it;
- DEMO tools: pause / resume / scenario / restart;
- all 14 scenarios (6 Mochi states checked by name), stale / UNKNOWN / MISSED specifics;
- 400 / 1000 / 1280 px layouts;
- GUI app under ASan + UBSan: 8 clicks applied, Ctrl+Q exit, no error;
- GUI app under Valgrind (cairo renderer): 3 clicks applied, exit 0;
- 18 evidence screenshots;
- app left running for review.

Fixed while testing:
- **App defects:**
  - the top bar was rebuilt on every minute change, so a click or keyboard focus could be lost;
  - the LCD column widened when an alert note was shown (GTK passes expand up from the label).
- **Test defects:** fixed without loosening any condition.
  - Mochi sampling aliasing: one screenshot took about 0.85 s, roughly the 0.9 s cycle.
  - Scroll logic for the bottom tabs and for widgets above the visible area.
  - Widget positions were logged on a timer instead of after a painted frame.
  - Clicks were sent before the new screen was drawn (about 20 s under Valgrind).

Not verified:
- real Linux PC (window manager, Wayland, HiDPI, GPU);
- mouse resizing;
- Orca / at-spi;
- GTK live region (not in GTK 4.14);
- whole-GUI leak check (LSan off for the GUI app; leaks are checked on the core);
- MVP-specific behaviour on GitHub Actions: CI covers a subset of the local checks.

GitHub Actions run 48648125074 (commit 66cf3ce): **success**.
- `mvp` job: success, 76 s. The log shows ctest 100% (3/3), the ASan/UBSan step, and "GUI checks passed".
- `gtk4-smoke` job: success, 113 s.

## 2026-12-10 — TASK 009-D: PO final review → Linux DEMO MVP approved, Issue #25

Reviewer: PO, over VNC (vnc://localhost:5902) with the Mac keyboard. Result reported by the PO: **12/12 PASS, no further feedback.** Claude did not run these steps; this section records the PO's report.

| # | Item | Result |
|---|---|---|
| 1 | VNC connection and Linux app running | PASS |
| 2 | Home design and Mochi animation | PASS |
| 3 | Countdown and train animation | PASS |
| 4 | Home / Trajet / Réglages navigation | PASS |
| 5 | FR / EN switch | PASS |
| 6 | Fictional address typed and saved | PASS |
| 7 | Address kept after quitting and relaunching the app | PASS |
| 8 | "Address search / GPS not connected" notices | PASS |
| 9 | DEMO scenario change and clock pause | PASS |
| 10 | Bottom tabs in a narrow window | PASS |
| 11 | Wide-window layout | PASS |
| 12 | French accent input and copy/paste | PASS |

Scope of these results:
- **Item 12:** the TASK 009-B open issue (ô, Mac↔Linux copy/paste over VNC) is recorded as passed in this review. The PO did not report individual characters or clipboard directions, so this is not a claim that every accented character or both clipboard directions were checked.
- **Item 7:** this covers relaunching the app. Settings live in `~/.config/metro-pocket/settings.ini` inside the `--rm` container with no volume. They are not kept after the container stops; this is by design.
- **Still not verified:** real Linux PC, Wayland, real GPU, HiDPI, Orca, whole-GUI leak check.
- **Still not implemented:** PRIM, GPS, real address search, Compact Mode, Linux packaging.


## 2026-12-10 — TASK 010-B: Windows 개발 환경 검증 + C# 공통 로직 (Issue #18)

상세: [WINDOWS_ENV.md](WINDOWS_ENV.md). 모든 Windows 결과는 GitHub Actions 표준 무료 runner에서 실제로 실행한 것이다. 최종 run은 [48666599149](https://github.com/JesuisJ/metro-pocket/actions/runs/48666599149)(commit 5afc231, success).

| 검사 | 환경 | 결과 |
|---|---|---|
| 공통 로직 77개 | Windows Server 2025, .NET 10.0.16, PC 시간대 UTC | 77/77 PASS, sweep 해시 `fa844de6…aa43` 일치 |
| 공통 로직 77개 | Ubuntu 24.04, PC 시간대 UTC / Asia/Seoul / America/New_York | 각 77/77 PASS, sweep 일치 |
| 공통 로직 77개 (보조) | macOS, 기존 .NET 6 SDK로 scratchpad 컴파일 (새 설치 없음), 4개 시간대 | 각 77/77 PASS, sweep 일치 |
| sweep 독립 비교 | Python `zoneinfo` | 1,359줄 중 불일치 0 |
| WinUI 3 빌드 | `dotnet publish` Release win-x64 self-contained | 성공 (32초, 467개 파일 171.2 MB, ZIP 65.5 MB) |
| 프로세스 실행 | ZIP을 새 폴더에 풀어 실행 | 3회 실행 모두 종료 코드 0. 오류 옵션은 2, 데이터 없음은 1 |
| 실제 GUI | UI Automation (PID 기준 창 탐색) | 창 생성 2.7–4.7초, 재실행 0.5초 |
| GUI 자동화 | 실제 마우스 클릭, SendInput 키보드, WindowPattern 닫기 | **43/43 PASS** |
| 스크린샷 | CopyFromScreen 4장 + PrintWindow 4장 | 픽셀 검사 PASS, Claude가 8장을 직접 열어 확인 |
| Artifact | windows-ui-probe, MetroPocket-win-x64, windows-locks-and-sweep | 업로드 확인 (API로 크기·만료일 조회) |

기존 플랫폼 회귀 (Mac 로컬, 2026-12-10~11). 이번 변경은 `apps/windows/`와 `.github/workflows/windows.yml`만 추가했고 다른 파일은 바꾸지 않았다(`git diff --name-only main...HEAD`로 확인).

| 플랫폼 | 명령 | 결과 |
|---|---|---|
| macOS | `swift test` (apps/macos) | 78 tests / 11 suites passed, exit 0 |
| iOS | `sh scripts/build-ios-sim.sh "iPhone 16e"` | 시뮬레이터 빌드·설치·실행(LAUNCHED), exit 0. XCUITest는 이번에 실행하지 않음 |
| Android | `gradlew --offline :core:test --rerun` + `sh scripts/android-app.sh build` | core 65 tests, 실패 0 / 디버그 APK 빌드 성공. 처음 실행 때는 Android SDK 환경 변수 없이 gradle을 직접 호출해 실패(SDK location not found)했다. 이는 회귀가 아닌 실행 방법 오류이며, 프로젝트 스크립트로 재실행해 통과 |
| Linux | `sh scripts/test-linux.sh` / `sh scripts/test-linux-app.sh` | 환경 검사 46 PASS(ctest 100%) exit 0 / 앱 검사 94 passed, 0 failed |

실패와 수정:
1. run 48664560745: C# CS0029(람다 `_` 매개변수). XAML WMC0001은 연쇄 오류였다.
2. run 48665080410: UI 스크립트에서 PowerShell 형식 문자열 오류. 스크립트 오류도 FAIL로 기록하도록 수정했다.
3. run 48665804421: 성공. 다만 스크린샷을 직접 보니 화면 캡처에 창 바깥 테두리가 섞여 있어 DWM 영역으로 수정했다(48666599149).

미검증: 실제 Windows PC, HiDPI, IME·키보드 배열, Narrator, Windows 10, ARM64, 사용자 직접 검수, NuGet 잠금 불일치 거부 동작, Windows에서 UTC가 아닌 PC 시간대.

## 2026-12-11 — TASK 010-C: Windows 네이티브 MVP (Issue #18)

상세: [WINDOWS_MVP.md](WINDOWS_MVP.md). 모든 Windows 결과는 GitHub Actions 표준 무료 runner(windows-2025, 1024 × 768, 배율 100%)에서 실제 WinUI 3 앱을 실행해 얻었다. 최종 run은 [48689572339](https://github.com/JesuisJ/metro-pocket/actions/runs/48689572339)(commit 1aa4cea, success).

| 검사 | 환경 | 결과 |
|---|---|---|
| 공통 로직 77개 | Windows Server 2025, PC 시간대 UTC | 77/77 PASS |
| 공통 로직 77개 | Ubuntu 24.04, UTC / Asia/Seoul / America/New_York | 각 77/77 PASS |
| WinUI 3 빌드 | `dotnet publish` Release win-x64 self-contained | 성공 (31초, 470개 파일 171.4 MB, ZIP 65.6 MB) |
| ZIP SHA-256 | Artifact `MetroPocket-win-x64` | `ADCB9602F772AA6208135F6AC557720936E65358F6640989B6999C764A6ED18F` |
| GUI 검사 1회차 | ZIP을 새 폴더에 풀어 실행, 실제 마우스·휠·키보드·창 테두리 끌기 | **200/200 PASS**, SKIP 0, 181초 |
| GUI 검사 2회차 | 〃 (새 폴더) | **200/200 PASS**, SKIP 0 |
| GUI 검사 3회차 | 〃 (새 폴더) | **200/200 PASS**, SKIP 0 |
| 스크린샷 | 회차당 44장 (화면 캡처 + PrintWindow) | 픽셀 검사 PASS, Claude가 주요 화면을 직접 열어 확인 |

GUI 검사 범위:
- 3개 화면 전환(상단 탭, 하단 탭, 단축키, Tab·Enter)
- FR/EN 전환과 저장
- 가상 주소·출발역 입력, 저장, 재실행 복원
- Mochi 6상태와 DEMO 시나리오 14개(실제 클릭)
- 카운트다운 감소와 그동안의 클릭 누락 0
- Mochi·열차 애니메이션 픽셀 변화, 동작 줄이기
- narrow·regular·wide 레이아웃, 마우스로 창 크기 변경, 화면보다 큰 창 제한
- 오류 종료 코드 5종, 반복 실행 3회 정상 종료, 로그 개인정보

wide 검사는 runner의 그래픽 어댑터 모드 1440 × 900으로 임시 전환해 수행하고 되돌렸다(저장 없음).

실패와 수정: 6번의 CI 중 5번 실패. 원인 내역:

| 구분 | 건수 | 내용 |
|---|---|---|
| 앱 결함 | 5건 | 이름 충돌 컴파일 오류, 애니메이션 설정 반영 지연, LCD 문구 잘림, 경로 행 높이, 화면보다 큰 창 |
| 검사 스크립트 결함 | 6건 | 스크롤·클릭·변수 이름·빈 사각형 처리 |
| 환경 | 1건 | runner의 "애니메이션 표시" 꺼짐 |

LCD 잘림과 경로 행 높이는 자동 검사가 아니라 스크린샷을 직접 보고 발견했다. 이 둘을 잡는 검사를 추가했다. 검사 조건 완화나 검사 삭제는 없다. 표는 [WINDOWS_MVP.md §4](WINDOWS_MVP.md#4-발견한-결함과-수정).

기존 플랫폼 회귀 (Mac 로컬, 2026-12-11). 이번 변경은 `apps/windows/`, `.github/workflows/windows.yml`, `scripts/make-windows-app-icon.py`, 문서뿐이다.

| 플랫폼 | 명령 | 결과 |
|---|---|---|
| macOS | `swift test` (apps/macos) | 78 tests / 11 suites passed |
| iOS | `sh scripts/build-ios-sim.sh "iPhone 16e"` | 시뮬레이터 빌드·설치·실행(LAUNCHED), exit 0. XCUITest는 실행하지 않음 |
| Android | `. scripts/android-env.sh` 후 `gradlew --offline :core:test --rerun` + `sh scripts/android-app.sh build` | core 65 tests, 실패 0 / 디버그 APK 빌드 성공 |
| Linux | `sh scripts/test-linux.sh` / `sh scripts/test-linux-app.sh` | 46 PASS, exit 0 / 94 passed, 0 failed |

Linux 앱 검사는 실행할 때마다 `docs/evidence/linux/` 스크린샷 일부를 다시 만든다(바이트 차이만 있음). 이 파일들은 커밋하지 않고 원래 상태로 되돌렸다. 한 번은 로컬 커밋에 섞였는데, push 전에 발견해 해당 커밋에서 빼고 고쳤다.

미검증: 실제 Windows PC, 사용자 직접 검수, Windows 10, ARM64, HiDPI 배율, IME·실제 키보드 배열, Narrator, 고대비, 터치, 장시간 실행, SmartScreen 동작, Windows에서 UTC가 아닌 PC 시간대.

## 2026-12-12 — TASK 010-D: Windows 사용자 검수 준비 (Issue #18)

앱 코드, CI workflow, 다른 플랫폼은 바꾸지 않았고 CI를 다시 실행하지 않았다. 아래는 검수 자료에 대한 검증이다.

| 확인 | 방법 | 결과 |
|---|---|---|
| 스크린샷 출처 | `gh run download 48691726706 -n windows-ui-probe` (main, commit 47eae14) | pass3 screenshots 44장 중 26장 사용(PrintWindow 20 + LCD 6) |
| 개인정보 | 스크린샷 속 입력값을 `ui-probe.ps1`의 가상 값과 대조 | 가상 주소 `8 rue de l'Exemple-Côté`, 가상 역 `Gare de l'Exemple`만 있음 |
| ZIP SHA-256 | Artifact의 `.sha256` 파일과 Mac `shasum -a 256` 비교 | 둘 다 `959F3039AE5FEA07122746AB461E2307573F1ACC2C819F65A372D66F80423BE5` |
| Artifact 만료 | `gh api .../runs/48691726706/artifacts` | `MetroPocket-win-x64` 2026-12-25T01:48:39Z, `windows-ui-probe` 2027-01-10T01:48:38Z |
| 검수 페이지 로딩 | Claude 내장 브라우저에서 열고 `document.images` 검사 | 이미지 34개 모두 로드(깨진 이미지 0) |
| 체크리스트·결과 복사 | 내장 브라우저에서 선택·메모 입력 후 요약과 미리보기 확인 | 시각 9개, PC 10개 항목. 집계와 미리보기 텍스트 갱신 정상, 미실행 항목은 별도 표시 |
| 레이아웃 | 내장 브라우저 좁은 폭(약 550px), headless Chrome 1280px 전체 렌더 | 표·이미지 넘침 없음 |

내장 브라우저는 페이지를 `data:` URL로 열어 localStorage가 꺼져 있었다. 자동 저장은 이 환경에서 확인하지 못했고, 꺼져 있어도 페이지가 오류 없이 동작하는 것만 확인했다. 클립보드 복사 버튼은 실제 브라우저에서 사용자가 누를 때 확인된다.

미검증: 실제 Windows PC 실행 항목 10개 전부(사용자 검수 대상), 그 외 [WINDOWS_REVIEW.md §6](WINDOWS_REVIEW.md#6-미검증-항목).

## 2026-12-12 — TASK 010-E: Windows AI 기반 최종 검증 (Issue #18)

실제 Windows PC 검수가 아니다. 모든 결과는 GitHub windows-2025 runner에서 얻었다.

| 검사 | 환경 | 결과 |
|---|---|---|
| 기존 증거 재분류 | main run 48691726706 (47eae14) | 200/200 × 3. 17개 검증 항목별로 [WINDOWS_VERIFICATION.md](WINDOWS_VERIFICATION.md)에 대응시켰다 |
| 복사·붙여넣기(신규 검사 4개) | run [48923870587](https://github.com/JesuisJ/metro-pocket/actions/runs/48923870587), commit 95ee5b7 | `paste_focus_by_click`, `paste_ctrl_v`(46/46자), `copy_ctrl_c`(46/46자), `clear_after_clipboard` 모두 PASS × 3 |
| GUI 전체 | 같은 run, ZIP을 회차마다 새 폴더에 풀어 실행 | **204/204 PASS × 3회 연속**, 실패 0 |
| 공통 로직 | Windows UTC + Ubuntu 3개 시간대 | 각 77/77 PASS |

앱 코드는 바꾸지 않았다(검사 스크립트만 추가). 미검증: 실제 PC, 사용자 시각 검수, SmartScreen, HiDPI, 실제 키보드·IME, Narrator, 고대비, 터치, 장시간 실행.

## 2026-12-12 — TASK 011-A: 5개 플랫폼 통합 품질 조사

조사 결과는 [TASK011_QUALITY_AUDIT.md](TASK011_QUALITY_AUDIT.md)에 있다. 이 조사를 위해 새로 실행한 플랫폼 테스트는 없다.

| 확인 | 방법 | 결과 |
|---|---|---|
| 공통 fixture 복사본 | `shasum`으로 shared/와 macOS 복사본 10개 비교 | 모두 동일 |
| 번역·토큰 복사본 | `cmp` | 동일 |
| 번역 키 | FR·EN 키 집합 비교 | 118 = 118, 빠진 키 없음 |
| fixture checkpoint 사용 | 4개 Core 테스트 코드 검색 | macOS·Android·Linux·Windows 모두 checkpoint 29개 전체 검사 |
| 로그 개인정보 | 로그 함수 중 주소·역 관련 출력 검색 | 해당 없음 |

## 2026-12-12 — TASK 011-B: 공통 규칙 sweep, 접근성 이름, 번역·리소스, 개인정보

**공통 계산 sweep:** 다른 플랫폼 출력이 아니라 독립 기준과 비교한다.
- 기준 구현 [`scripts/reference-sweep.py`](../scripts/reference-sweep.py)는 Python 표준 라이브러리만 쓴다.
- 기준 결과는 [`shared/expected/sweep.txt`](../shared/expected/sweep.txt)(1,359줄)이다.
- 규칙과 경계 결정은 [RULES_REFERENCE.md](RULES_REFERENCE.md)에 적었다.

| 검사 | 결과 |
|---|---|
| 기준 구현 첫 비교(C# CI 산출물 대비) | 375줄 차이. 모두 명세에 없던 경계 3개(경로 출발 정각, 0분 뒤 열차, MISSED 때 표시 항목)에서 생겼다. 디자인 의도에 맞춰 기준을 정했고, 4개 구현은 모두 이미 그렇게 동작했다. 앱 코드 변경 없음 |
| 기준 결과 = C# sweep | 0줄 차이. 해시 `fa844de6…`로 기존 Windows 해시와 같다 |
| Swift `SweepTests` (macOS·iOS 공통 Core) | PASS. 음성 검사: 기준 파일 100번째 줄을 바꾸면 "line 100"으로 실패한다(확인 후 복구) |
| Kotlin `SweepTest` (Android) | PASS. 같은 음성 검사에서 failures=1로 실패한다(확인 후 복구) |
| C `/rules/sweep-matches-reference` (Linux) | PASS. ctest 3개 시간대(Paris·New York·Seoul), ASan·UBSan·Valgrind 포함. core 55 → 56개 |
| C# `SweepMatchesIndependentReference` (Windows) | PASS. Windows 78/78, Ubuntu 3개 시간대 각 78/78. 첫 CI(run 48934967725)는 Windows checkout이 CRLF로 바꿔 1,359줄 모두 달랐다. `.gitattributes`로 LF를 고정했다(commit 2c7b86d) |

**접근성 이름 자동 검사:** 버튼·입력 칸·스위치에 읽을 이름이 있는지, 카운트다운·Mochi 말풍선·DEMO 배지가 텍스트를 가지는지 확인한다. FR·EN 3개 화면이 대상이다.

| 플랫폼 | 검사 | 결과 |
|---|---|---|
| iOS | XCUITest `testEveryControlHasAnAccessibleName` | 전체 7/7 PASS(iPhone 17 Pro 시뮬레이터) |
| Android | Compose UI 테스트 `everyControlHasAnAccessibleName` | 전체 UI 9/9 PASS(에뮬레이터 API 36) |
| Windows | GUI 검사 `a11y_controls_named_*` 6개 | PASS × 3(run 48935540608) |
| macOS | 별도 자동 검사 없음. iOS와 같은 SwiftUI 구성 요소를 쓴다 | 미검증 |
| Linux | AT-SPI 검사 환경 없음 | 미검증 |

화면 낭독기(VoiceOver·TalkBack·Orca·Narrator)로 실제로 읽어 보지는 않았다.

**번역·리소스:** [`scripts/check-shared-resources.py`](../scripts/check-shared-resources.py)로 확인했다. 결과 표는 [SHARED_RESOURCES.md](SHARED_RESOURCES.md)에 자동 생성된다.
- FR·EN 키는 118 = 118이고, 빈 값과 `{m}` 같은 자리표시자 불일치는 0건이다.
- 색 토큰 10개가 DESIGN.md 표와 같다.
- fixture 10개가 4개 구현의 목록에 모두 있다. sweep 기준 결과와 기준 구현의 출력이 같다.
- 코드에서 직접 찾은 키 수: macOS·iOS 113, Android 107, Linux 109, Windows 108.
- 어느 플랫폼 코드에도 없는 키 4개(`nextDayShort`, `search`, `searchOff`, `updatedAt`)는 디자인 프로토타입에서만 쓰인다. 확실하지 않아 삭제하지 않았다.

**개인정보·설정:** 모두 가상 주소만 썼다.
- **Linux:** 앱 안에서 Ctrl+C·Ctrl+V 클립보드 검사를 추가했다. 주소 칸에서 복사해 역 칸에 붙여넣고 저장하면, 두 값이 같은 가상 주소로 저장된다. PASS.
- **Linux 전체 앱 검사 95/95 PASS.** 같은 날 2회차 실행은 4번 구역에서 위젯 목록이 늦게 그려져 6개가 실패했고, 다시 실행하자 모두 통과했다(검사 수정 없음, 간헐 실패로 기록).
- **Windows:** `--settings` 없이 실행해 기본 위치 `%LOCALAPPDATA%\MetroPocket\settings.json`에 저장한다. 그 파일의 ACL에 Everyone·Users·Authenticated Users·Guests·Interactive 허용 항목이 없어야 한다(`default_settings_saved`, `settings_acl_user_only`).
- **macOS·iOS** UserDefaults, **Android** SharedPreferences(MODE_PRIVATE)는 OS 기본 보호에 맡긴다. 로그에 주소·역을 쓰는 코드는 5개 플랫폼 모두 없다.

**Windows CI:** run [48935540608](https://github.com/JesuisJ/metro-pocket/actions/runs/48935540608)(commit 2c7b86d, workflow_dispatch)
- **GUI 검사:** 215/215 PASS × 3회 연속. 기존 204개에 11개를 더했다: 접근성 6개, 기본 경로 실행 3개(창·준비·정상 종료), 기본 설정 저장, ACL. 기존 검사는 하나도 빠지지 않았다.
- **기본 설정 파일 ACL:** 허용 항목은 SYSTEM, 실행 사용자, Administrators뿐이다.
- **Linux CI:** run 48934967714(commit d1a263a) 성공.

**회귀 결과:**

| 플랫폼 | 명령 | 결과 |
|---|---|---|
| macOS | `swift test` | 79 tests / 12 suites PASS |
| iOS | `sh scripts/test-ios-ui.sh` | 7/7 PASS |
| Android | `sh scripts/test-android.sh` | 39/39 PASS(core 66, UI 9). 1회차에서 막 부팅한 에뮬레이터의 키보드가 늦게 떠 키보드 관련 검사가 실패했다. 다시 실행하자 모두 통과했다 |
| Android(에뮬레이터 없는 검사) | `sh scripts/ci-android.sh` | 8/8 PASS |
| Linux | `sh scripts/test-linux-app.sh` | 95/95 PASS |

기존 테스트를 지우거나 줄이거나 건너뛰지 않았다. Windows 디자인(DEMO 배지, 탭 위치, 초 표시, 경로 띠)과 Compact Mode는 바꾸지 않았다.

## 2026-12-12 — TASK 011-C: 5개 플랫폼 CI (Issue #19)

workflow 5개가 같은 commit `542f692`에서 모두 성공했다. Android만 수정 후 `3429906`에서 성공했다.

| workflow | run | 결과 |
|---|---|---|
| `shared` | [48936769806](https://github.com/JesuisJ/metro-pocket/actions/runs/48936769806) | 성공. 기준 sweep이 UTC·Seoul·New York에서 같음. 번역·토큰·fixture 목록 OK |
| `apple` macOS | [48936769882](https://github.com/JesuisJ/metro-pocket/actions/runs/48936769882) | 성공. Xcode 26.3, `swift test` 79/79(sweep 포함 확인), `.app` 빌드와 서명 검증, 복사본이 `shared/`와 같음 |
| `apple` iOS | 같은 run | 성공. iPhone 16 Pro 시뮬레이터, XCUITest 7/7(접근성 이름 포함), 약 29분 |
| `android` | [48937718092](https://github.com/JesuisJ/metro-pocket/actions/runs/48937718092) | 성공. 9/9: core 66개(sweep 포함), 디버그 APK, 테스트 APK, INTERNET 권한 없음, SDK 수준, 공통 파일 바이트 일치 |
| `linux` | [48936769854](https://github.com/JesuisJ/metro-pocket/actions/runs/48936769854) | 성공. ctest 56개(`/rules/sweep-matches-reference` 포함), sanitizer, Valgrind, GTK 4 앱 검사 |
| `windows` | [48936769813](https://github.com/JesuisJ/metro-pocket/actions/runs/48936769813) | 성공. 공통 로직 78/78 × 4(Windows + Ubuntu 3개 시간대), GUI 검사 215/215 × 3 |

**Android 첫 실행 실패(run 48936769862)와 수정:**
- **원인:** 의존성 검증 파일을 로컬 offline 캐시로 만들어서, BOM/POM 4개의 해시가 빠져 있었다. 검증이 빌드를 막았다.
- **수정:** 빈 Gradle 홈에서 다시 만들었다. Linux runner가 쓰는 `aapt2-…-linux.jar` 해시도 Gradle로 확인해 추가했다.
- **확인:** 또 다른 빈 Gradle 홈에서 엄격 모드로 9/9 통과한 뒤 push했다.
- **함께 고친 것:** 이 실패 때 "INTERNET 권한 없음" 검사는 APK가 없는데도 통과했다. APK가 있어야 통과하도록 고쳤다.

**보안·비용:**
- 모든 workflow가 `contents: read` 권한만 쓰고, secrets는 없다.
- Action은 checkout·setup-dotnet·upload-artifact를 모두 commit SHA로 고정했다. `linux.yml`의 `@v4` 태그도 SHA로 바꿨다.
- 모든 job에 timeout과 concurrency가 있다.
- 공개 저장소 표준 runner만 써서 비용은 없다.

**CI에서 하지 않는 것:**
- Android 에뮬레이터 UI 테스트와 실행 검사(로컬 `test-android.sh`)
- Linux 전체 앱 검사 95개(로컬 `test-linux-app.sh`)
- 실제 기기

## 2026-12-12 — TASK 011-D: README·문서 통합

**바꾼 문서:**
- README.md를 다시 썼다.
  - 5개 플랫폼의 실제 실행 스크린샷을 넣었다.
  - 플랫폼별 검수 수준, 기능 상태, 빌드·실행 방법, 테스트·CI 표, 한계를 정리했다.
  - Compact Mode는 macOS 전용이라고 명시했다.
  - 데이터 출처와 라이선스 섹션은 유지했다.
- ARCHITECTURE.md에 공통 규칙 검증 구조, 플랫폼별 설정 저장, CI 표를 더했다.
- ROADMAP.md의 현재 상태 표를 바꿨다.
- LINUX_MVP.md·WINDOWS_MVP.md의 최신 수치를 고쳤다.
- TASK011_QUALITY_AUDIT.md에 처리 결과를 더했다.

**확인:**
- README 수치는 이 문서의 011-B·011-C 결과와 대조했다(79, 7, 66·9·39, 56·95, 78·215).
- README가 가리키는 파일과 이미지 경로가 저장소에 있는지 스크립트로 확인했다.

## 2026-12-12 — TASK 012-A · 012-B: PRIM 조사와 연동 설계 (문서만)

앱 코드와 테스트를 바꾸지 않았고, 이번 단계에서 새로 실행한 플랫폼 테스트나 CI는 없다. 실제 PRIM API 요청도 하지 않았다(키 없음).

| 확인 | 방법 | 결과 |
|---|---|---|
| PRIM 사이트 상태 | 내장 브라우저, 로그인 없음 | 운영 중. API 상세·도움말 페이지가 반복해서 다시 불러와짐(React #418, HTTP 405) |
| 자동 요청 | `curl` | HTTP 403 (우회하지 않음) |
| 토큰 절차, 지원 연락처 | 공식 페이지 직접 열람 | [PRIM_ACCESS.md](PRIM_ACCESS.md) 3·5절 |
| 쿼터 | transport.data.gouv.fr(직접 열람) + PRIM(검색 요약) | 출처끼리 다름. 신규 토큰 1,000건/일 기준으로 설계 |
| 라이선스 원문 | PRIM 403, IDFM 포털 TLS 오류 | 미확인. Issue #23 유지 |

**후속 안정성 항목:** 011-B·C에서 해결된 것으로 보지 않는다. Issue #28로 관리한다.
- Linux 앱 검사 간헐 실패(위젯 목록 지연)
- Android 부팅 직후 키보드 지연
- C·C# sweep 테스트의 음성 검사(기준 파일을 망가뜨렸을 때 실패하는지) 미실시

## 2026-12-12 — TASK 011-E: 테스트 안정성 (Issue #28)

### 1. Linux 앱 검사 간헐 실패 — 원인 확인, 수정, 연속 3회 통과
- **재현 방법:**
  - 4절의 클릭 순서(탭 → 언어 → 탭)를 임시 스크립트로 반복했다.
  - 컨테이너 안에서 core 테스트와 Valgrind를 동시에 돌려 부하를 걸었다.
  - 임시 스크립트는 scratchpad에만 두었다.
- **로그 추가 (테스트 로그 전용, `apps/linux/app/testlog.c`):**
  - 창이 받은 GDK 버튼 이벤트: `raw=down`, `raw=up`
  - 창의 클릭 제스처: `press=`, `release=`
  - GTK의 취소: `gesture=cancel`, `gesture=unpaired-release`
- **원인 (로그로 확인):**
  - 앱은 클릭을 받았다. down과 up이 1 ms 간격으로 모두 들어왔다.
  - 그런데 그 사이에 GTK가 클릭 제스처를 취소했다. 그래서 버튼의 `clicked`가 나지 않았다.
  - 다시 그리기 문제는 아니었다. 위젯 목록은 완전했고, press 이후 다시 그린 흔적도 없었다.
  - 실패는 매번 상단 탭이었고, 직전 클릭이 상단 막대를 다시 만든 직후였다.
  - GTK 내부에서 무엇이 취소했는지는 끝까지 찾지 못했다(아래 "남은 문제").
  - 011-B의 "no widget lang-fr" 연쇄 실패도 이 방식으로 한 번 재현했다. 탭 클릭이 빠져 화면이 바뀌지 않았다.
- **처음 세운 가설은 틀렸다:**
  - 가설: 포인터 위치를 GTK가 아직 처리하지 않았다.
  - 확인: 앱이 "포인터가 목표 위에 있다"(`hover=`)고 기록한 뒤에 눌러도 실패했다(313회 중 7회).
- **수정:**
  - 테스트가 버튼을 1 ms(`xdotool click`)가 아니라 50 ms 동안 누른다(`mousedown`, `sleep 0.05`, `mouseup`). 실제 마우스 클릭에 가깝다.
  - 누르기 전에 앱의 `hover=` 줄로 포인터가 목표 위에 있는지 확인한다. 화면 준비 기준이고, 시간이 아니다.
  - 같은 클릭을 CI 스크립트(`ci-app-check.sh`)에도 적용했다.
  - 재시도는 넣지 않았다. 검사 기준도 바꾸지 않았다.
  - 결과를 버리던 `wait_state … >/dev/null` 3곳을 실제 검사로 바꿨다. 실패가 이후 검사로 번지지 않고 그 자리에서 보인다.

| 조건 (부하 동일) | 클릭 수 | 클릭 유실 |
|---|---|---|
| 기존 1 ms 클릭, 부하 없음 | 105 | 0 |
| 기존 1 ms 클릭, 부하 | 1,462 | 9 (0.6%) |
| 1 ms + `hover=` 확인 | 313 | 7 |
| **50 ms + `hover=` 확인 (최종)** | **700** | **0** |

- 유실률이 0.6%라면 700회 연속 무유실이 나올 확률은 약 1.5%다. 강한 근거지만 증명은 아니다.
- **최종 전체 검사:** `sh scripts/test-linux-app.sh` **109/109 PASS, 연속 3회**, exit 0.
  - 기존 95개에 14개를 더했다: 음성 검사 1, 결과를 버리던 대기 3, 접근성 7, 가짜 키 3.
- **CI 스크립트 로컬 재현:** `ci-app-check.sh`를 CI와 같은 `docker run` 옵션으로 실행했다. exit 0, "GUI checks passed".

### 2. Android 부팅 직후 키보드 지연 — 원인 확인, 입력 준비 확인 추가, 연속 3회 통과
- **측정 (콜드 부팅, snapshot 불러오기 실패 확인):**
  - `sys.boot_completed=1` 시점에 기본 키보드(LatinIME)가 아직 연결되지 않았다(`mBoundToMethod=false`).
  - 5.8초 뒤에 연결됐다(`dumpsys input_method`를 0.5초 간격으로 확인).
- **Mac에 부하가 걸린 상태의 콜드 부팅 (Linux 부하 검사를 동시에 돌림):**
  - System UI와 phone에서 ANR이 났다(`am_anr` 4건).
  - "System UI isn't responding" 창이 포커스를 잡고 사라지지 않았다.
  - 이 상태에서는 키보드가 뜨지 않는다. adb로 입력한 글자도 그 창으로 간다.
  - 011-B 1회차의 증상과 같다: 키보드 5초 안에 안 뜸 → 입력 검사 실패 → 이후 실패 연쇄.
- **수정 (`scripts/test-android.sh`의 0절, 입력 준비 확인):** 최대 120초 동안 다음을 기다린다.
  - 부팅 완료
  - 기본 IME 연결(`mBoundToMethod=true`, `mCurId` = 기본 IME)
  - 포커스 창이 ANR 창이 아님
- ANR 창이 있으면 원인을 출력하고 **그 자리에서 멈춘다.** ANR 창을 자동으로 닫지 않는다.
- UI 테스트(5초 키보드 대기 포함)와 검사 범위는 바꾸지 않았다.
- **확인한 것:**
  - ANR 창이 있는 에뮬레이터에서 준비 확인이 실패했다(음성 확인).
  - 창을 닫자 통과했다.
- **결과:** 에뮬레이터를 끄고 콜드 부팅했다(53 s). 곧바로 `sh scripts/test-android.sh` **40/40 PASS, 연속 3회**.
  - 39개 + 입력 준비 확인 1개.
  - 이번 부팅에서는 ANR 0건이었다(부하 없음).
  - 증거 PNG는 검사가 다시 만든 것이라 `git checkout`으로 되돌렸다.

### 3. C·C# sweep 음성 검사
| 코어 | 방법 | 결과 |
|---|---|---|
| Swift·Kotlin (011-B) | 기준 파일을 망가뜨리고 테스트 실행(수동 1회) | 실패 확인 → 원복 후 통과 |
| C (Linux) | `apps/linux/tests/sweep-negative.sh` | 아래 |
| C# (Windows 코어, Ubuntu job) | `windows.yml`의 음성 검사 step | CI 결과는 아래 CI 절 |

- **C 음성 검사 (`apps/linux/tests/sweep-negative.sh`):**
  - `shared/`를 임시 폴더에 복사한다. 원본은 컨테이너에 읽기 전용으로 마운트된다.
  - 복사본 100번째 줄의 4번째 칸을 `XXX`로 바꾼다. 한 줄만 바뀌었는지 먼저 확인한다.
  - 그 복사본으로 따로 빌드한 `test-core`의 `/rules/sweep-matches-reference`가 실패해야 한다(exit 134). 1줄 차이와 line 100이 보고돼야 한다.
  - 원본 내용으로 되돌리면 같은 바이너리가 통과해야 한다.
  - 로컬 앱 검사 3회와 CI 스크립트 로컬 재현에서 모두 OK였다.
- **C# 음성 검사:**
  - 임시 저장소 루트를 만든다. 그 안에 `shared/` 복사본을 넣고 `apps/`는 링크로 둔다. `MP_REPO_ROOT`로 그 루트를 지정한다.
  - 같은 위치를 망가뜨렸을 때 다음을 확인한다:
    - 테스트 exit가 0이 아님
    - `SweepMatchesIndependentReference`만 실패
    - 메시지에 "expected <0> but was <1>"와 `line 100`
  - 원본으로 되돌리면 전체가 통과해야 한다.
  - Mac에는 .NET이 없어(설치 금지) CI에서만 실행한다.
- **Swift·Kotlin과 다른 점:** C·C#은 이제 CI에서 매번 자동으로 실행된다. Swift·Kotlin은 011-B의 수동 1회 기록뿐이다.

### 4. 접근성 자동 검사
- **Linux (구현, 설치 없음):**
  - GTK의 테스트 접근성 백엔드 `GTK_A11Y=test`와 공개 API `gtk_test_accessible_*`를 쓴다.
  - 조작할 수 있는 모든 컨트롤(버튼, 입력칸, 스위치 등)을 검사한다. 숨김 처리된 장식은 뺀다.
  - 이름으로 인정하는 것: 접근성 이름, labelled-by 관계, 보이는 글자.
  - 3개 화면 × FR/EN에서 모두 이름이 있었다(홈 4, 경로 3, 설정 25개).
  - **음성 검사:**
    - 위치 스위치의 이름 지정을 잠시 지우자 `switch|settings-location|0`이 나왔다. 되돌리자 1이 나왔다.
    - 처음에는 `GTK_A11Y` 없이 검사해서 스위치가 이름이 있는데도 0으로 나왔다. AT-SPI 버스가 없으면 접근성 context가 없기 때문이다.
    - 이 문제를 음성 검사에서 발견해 고쳤다.
- **macOS (불가, 기록):**
  - 화면 밖 `NSHostingView`의 NSAccessibility 트리를 시험했다. 자식이 0개였다(run loop를 돌려도 같음).
  - SwiftUI는 보조 기술 클라이언트가 붙어야 트리를 만든다. 클라이언트는 macOS 손쉬운 사용 권한(TCC)이 필요하다. 이번 작업 범위 밖이라 하지 않았다.
  - 시험 코드는 지웠다. macOS `swift test`는 79/79 통과로 그대로다.
  - 공통 SwiftUI 부품은 iOS XCUITest의 접근성 이름 검사(011-B)로 일부 확인된다.
- **화면 낭독기:** VoiceOver, Orca, TalkBack, Narrator 모두 실행하지 않았다. **미검증.**

### 5. API 키 보안 준비 (실제 키 없음, 요청·열람하지 않음)
- **`secret-scan.sh` 결함 수정:**
  - 대소문자를 구분해서 `PRIM_API_KEY=<값>`을 놓치고 있었다.
  - 대괄호 표현식 안의 `\]` 때문에 `KEY=값`, C# 형식도 놓치고 있었다. 자체 검사의 첫 실행에서 4건 실패로 발견했다.
  - 추가로 잡는 것: `apikey:` 헤더, `Bearer`, 추적·staged `.env*`, Git 제외가 풀린 `.env`.
- **`secret-scan-selftest.sh` 14/14 PASS:**
  - 실행할 때마다 무작위 `FAKE…` 키를 만든다.
  - 임시 저장소에서 다음 형식이 모두 차단된다:
    - `.env` 형식, 소문자 키
    - Kotlin·C#·Swift 형식
    - 헤더, Bearer
    - staged만 된 키, 삭제됐지만 이력에 남은 키
    - `.env` 커밋, `.env.staging`, Git 제외 해제
    - noreply가 아닌 작성자
  - 깨끗한 저장소는 CLEAN이 나온다. 출력에 키 값이 없다.
- **`secrets.yml`:** 모든 push·PR에서 위 두 스크립트를 실행한다. CI 러너에서는 러너 자체의 사용자·호스트 이름 검사를 하지 않는다. 이름이 "runner"라서 오탐이 나기 때문이다.
- **Linux 7b절:** 가짜 키를 주면 PRIM 공급자가 선택된다. 아직 미구현이라 UNKNOWN 상태와 `ERROR: notConfigured`가 나온다. 키는 어떤 출력에도 없다. `METRO_POCKET_DEMO=1`이면 DEMO가 우선한다.
- **설계 보완:** [REALTIME_DATA_DESIGN.md](REALTIME_DATA_DESIGN.md) 7.1절 (뒤 4자만 표시, 비밀번호 입력 위젯, 배포 빌드는 `.env`를 읽지 않음, 키 지우기, 0600 파일 권한 테스트).

### 6. 그 밖의 실행
- `swift test` (macOS) 79/79 통과
- `sh scripts/secret-scan.sh` CLEAN

### 7. CI (commit 9f6c147, push 1회)
| workflow | run | 결과 | 확인한 내용 |
|---|---|---|---|
| `secrets` (신규) | 49004255886 | success | 자체 검사 14 passed, 0 failed. `SECRET SCAN: CLEAN` |
| `linux` | 49004255866 | success | C 음성 검사: "sweep test failed (exit 134), 1 differing line, line 100 reported" → "restored … passed". GUI checks passed |
| `windows` | 49004255854 | success | C# 음성 검사: 망가뜨린 기준으로 `RESULT: 78 tests, 77 passed, 1 failed`(SweepMatchesIndependentReference, line 100) → 원복 후 78/78. 3개 시간대 78/78, Windows 78/78, GUI job 성공 |
| `shared` | 49004255850 | success | `apps/**` 변경으로 실행 |
| `apple`, `android` | — | 실행 안 됨 | 이번 변경 경로가 아님. 로컬 `swift test` 79/79, `test-android.sh` 40/40 ×3 |

## 2026-12-12 — TASK 014-A · 014-B · 014-C: 포트폴리오, 시연 페이지, Case Study (Issue #29·#30·#31)

앱 코드와 CI 설정은 바꾸지 않았다. 실제 PRIM 요청은 하지 않았다.

### 1. 시작 전 정리
- Linux 테스트 컨테이너 `metro-pocket-linux`를 `docker stop`으로 멈췄다.
  - 이 컨테이너는 테스트 스크립트가 `--rm`으로 만든 것이라 멈추면서 자동으로 지워졌다.
  - 저장소 폴더만 연결해 쓰던 컨테이너라 지워진 데이터는 없다. 이미지 10개와 볼륨 9개는 그대로다.
- Android 테스트용 Gradle daemon(`./gradlew --stop`)과 adb server(`adb kill-server`)를 멈췄다. 남은 에뮬레이터·qemu 프로세스는 없다.
- `main` = `origin/main` = `3737184`. 작업 트리는 깨끗했다.

### 2. 시연 페이지 자동 검사 — `sh scripts/test-demo-page.sh` 40/40 PASS (종료 코드 0)
- 실행 환경: 로컬 Google Chrome headless. 임시 프로필을 쓰고 모든 호스트를 막았다(`--host-resolver-rules="MAP * ~NOTFOUND"`).
- 검사 페이지: `docs/demo/tests/demo-test.html`. iframe에 `docs/demo/index.html`을 띄워 검사한다.
- 검사 내용:
  - 14개 섹션, 목차 링크, FR/EN 문단 짝(142 = 142)
  - 외부 스크립트·스타일·폰트·이미지 없음. 불러온 자원은 모두 `file:`
  - 스크린샷 파일 62개(두 언어, Mochi 6상태 × 4개 앱) 모두 로딩. 대체 텍스트와 크기 지정
  - 언어 전환: 글, 이미지, 대체 텍스트, `aria-pressed`
  - 플랫폼 탭 5개: 클릭, 화살표 키, `#linux` 링크
  - Mochi 상태 전환, 확대 보기(열기, 다음, Esc, 포커스 복귀, 설명 언어)
  - 개인정보 문자열 없음(이메일, 홈 경로, 전화번호, 키 형식)
  - 320·390·768·1280·1440px × FR/EN × 플랫폼 5개에서 가로 스크롤 없음, 버튼 40×40px 이상, JavaScript 오류 없음
- **음성 검사:** 페이지를 일부러 망가뜨렸다(이미지 경로 1개, 2000px 요소, EN 문단 1개 삭제, 로드 직후 JS 오류). 그 결과:
  - 첫 실행: 7개 FAIL. 다만 JS 오류는 **잡지 못했다.**
  - 원인: 검사 쪽 오류 수신기가 페이지 로드 뒤에 붙었다.
  - 수정: 페이지 `<head>`에서 오류를 모으도록 바꿨다.
  - 다시 실행: JS 오류 6개 FAIL(데스크톱 + 5개 너비).
  - 원본으로 되돌린 뒤 40/40.
- 시연 페이지 스크린샷 6장: `docs/demo/screenshots/` (`sh scripts/test-demo-page.sh shots`). 직접 열어 확인했다.
  - 확인 중 고친 것:
    - 제목 글꼴의 C가 O처럼 보이는 문제(일반 글꼴로 변경)
    - 확대 보기 설명에 두 언어가 붙는 문제
    - Android 130% 캡처 설명(실제로는 설정 화면)
  - 처음 찍은 모바일 사진이 잘린 원인은 headless Chrome의 최소 창 폭이었다. 레이아웃 결함이 아니었다.

### 3. 문서 검사
- README, `docs/portfolio/*.md`, `docs/demo/index.html`의 상대 링크·이미지 103개를 스크립트로 확인했다. 실제 누락은 0개다.
  - "state" 1건은 JavaScript 문자열을 잘못 잡은 것이다. 해당 이미지 24개는 위 페이지 검사에서 로딩을 확인했다.
- 수치는 이 문서의 기존 결과에서만 가져왔다: Linux 109, Android 40, macOS 79, iOS 7, Windows GUI 215, Core 78, sweep 1,359줄.

### 4. 범위 밖 · 미실행
- GitHub Pages, 외부 호스팅, 공개 URL: 하지 않음(별도 승인 필요) → 이후 TASK 014-D에서 승인받아 공개했다(아래 절)
- 앱 재빌드와 플랫폼 테스트 재실행: 하지 않음(앱 코드 변경 없음)
- 실제 브라우저 여러 종류(Safari, Firefox), 실제 휴대폰에서 페이지 열기: 미실행. Chrome headless만 확인

## 2026-12-12 — TASK 014-D: 시연 페이지 GitHub Pages 공개 (Issue #32)

공개 URL: <https://jesuisj.github.io/metro-pocket/>
commit `65a7786`(배포), `cdba44e`(확대 보기 수정·링크). 모든 push 전 `sh scripts/secret-scan.sh` → `SECRET SCAN: CLEAN`, 종료 코드 0을 확인한 뒤 별도 단계로 push했다.

### 1. 배포 결과물 만들기 — `python3 -I scripts/build-pages.py --out <dir>`
- 결과: `PAGES BUILD: OK`, 67개 파일(index.html + 스크린샷 62개 + 폰트 2개 + OFL 라이선스 2개), 약 7.5 MB. CI 로그도 같은 67개.
- 파일 선정: 페이지가 실제로 참조하는 경로만 복사한다(allow-list). `.md` 링크는 GitHub의 문서 주소로 바꾼다.
- 자동 거부 조건: 숨김 파일, `.md`·`.log`·`.env`·`.git`·`CAREER`·`secret`·`token` 이름, html/png/ttf/txt 밖의 형식, 이메일·`/Users/`·`/home/`·`C:\Users`·키 패턴·`file://`, PNG 메타데이터.
- **처음 빌드에서 막힌 것 2가지:**
  1. OFL 폰트 라이선스 원문의 저작자 연락처를 이메일로 감지했다. 공개 라이선스 원문은 그대로 배포해야 하므로, 이 두 파일만 이메일 검사에서 제외했다(다른 검사는 그대로).
  2. 스크린샷 38개에 PNG 메타데이터(eXIf, iOS는 XMP iTXt)가 있었다. 내용은 "Screenshot", 방향값뿐이고 개인정보는 없었다. 그래도 배포본에서는 텍스트·EXIF·시간 chunk를 빼고 복사한다. 이미지 데이터(IHDR/IDAT)는 원본과 62/62 동일함을 확인했다.
- **음성 검사:** 빌드 결과에 `.env`, `CAREER_KIT.md`, `run.log`, 로컬 경로·가짜 키 문자열, 메타데이터가 있는 PNG를 일부러 넣었다. 검사가 11건을 모두 잡았다.

### 2. 배포 workflow — `.github/workflows/pages.yml`
- 공식 action을 commit SHA로 고정: `actions/checkout` v7.0.1, `actions/upload-pages-artifact` v5.0.0(`fc324d35…`), `actions/deploy-pages` v5.0.1(`368f8252…`).
- 권한: 기본 `contents: read`. `pages: write`·`id-token: write`는 deploy job에만. 비밀값 사용 없음. 무료 `ubuntu-24.04` runner.
- Pages 설정: `gh api -X POST repos/JesuisJ/metro-pocket/pages -f build_type=workflow`(PO 승인). 결과: `build_type: workflow`, `https_enforced: true`.
- 실행:
  - pages run 49020153444(`65a7786`) success: build, deploy 모두 성공. secrets run 49020153376 success
  - pages run 49020775160(`cdba44e`) success. secrets run 49020775201 success
  - 다른 플랫폼 CI는 path filter로 실행되지 않았다.

### 3. 공개 URL 검사
- **접속:** `curl` 결과 `200 text/html`(로그인 없음). `http://`로 접속하면 `301`으로 https로 이동한다.
- **배포 내용 = 로컬 allow-list 빌드:** 67개 파일 모두 공개 URL에서 받아 SHA-256을 비교했다. 67/67 동일(두 번째 배포 후 다시 확인).
- **비공개 파일 미노출(404):** `docs/portfolio/CAREER_KIT.md`, `README.md`, `.env`, `.env.example`, `.git/config`, `.git/HEAD`, `.github/workflows/pages.yml`, `CLAUDE.md`, `docs/TEST_REPORT.md`, `docs/AI_WORKFLOW.md`, `scripts/secret-scan.sh`, `scripts/build-pages.py`, `docs/demo/tests/*`, `apps/macos/Package.swift`, `shared/translations/strings.json`, `LICENSE` 등 18개 경로 모두 404.
- **자동 검사 — `sh scripts/test-demo-page.sh url https://jesuisj.github.io/metro-pocket/`: 41/41 PASS, 종료 코드 0**
  - 브라우저는 다른 사이트의 페이지를 로컬 검사 페이지가 읽지 못하게 막는다. 그래서 `docs/demo/tests/public-proxy.py`(표준 라이브러리, 127.0.0.1)가 검사 페이지와 공개 파일을 한 주소로 묶어 준다. 공개 파일은 매번 공개 URL에서 그대로 받아 온다. Chrome은 이 로컬 주소 외의 모든 호스트에 접속할 수 없다.
  - 같은 검사를 원본 `docs/demo/index.html`(41/41)과 로컬 빌드 사이트(`site` 모드, 41/41)에도 실행했다.
  - 이 검사는 다음을 본다: 14개 섹션, FR/EN 142=142, 스크린샷 62개 로딩, 외부 요청 0(같은 출처만), 언어 전환, 5개 플랫폼 탭과 방향키, `#linux` 주소, Mochi 상태, 확대 보기와 Escape, 개인정보 문자열 없음, 320·390·768·1280·1440px에서 가로 스크롤 없음, 버튼 40×40px 이상, JavaScript 오류 0.
- **실제 브라우저(Claude 앱 내장 브라우저, `https://jesuisj.github.io` 원본):**
  - 이미지 31/31 로딩, 외부 출처 요청 0, `mpErrors` 0, 1024px 가로 스크롤 없음.
  - GitHub 문서 링크 6개는 모두 200(`curl -L`).
- **공개 사이트에서 찾은 결함 1건 — 수정함:**
  - 증상: 영어 화면에서 프랑스어로 바꾼 직후 Windows 스크린샷을 확대하면 영어 그림(`home-en-regular.png`)이 나왔다.
  - 원인: 확대 보기가 `currentSrc`를 썼는데, 이 값은 새 그림을 다 받기 전까지 이전 그림을 가리킨다.
  - 수정: `src` 속성을 쓰도록 바꿨다(`cdba44e`). 재배포 후 같은 순서로 다시 조작해 `home-fr-regular.png`가 나오는 것을 확인했다.
  - 같은 순서를 재현하는 회귀 검사를 추가했다(40 → 41개). **다만 headless Chrome의 로컬 파일에서는 수정 전에도 통과한다.** 그림이 바로 로드되어 경합이 생기지 않기 때문이다. 그래서 이 수정의 실제 증거는 공개 사이트에서 직접 조작한 결과다.
- **스크린샷(공개 URL, 커밋하지 않음):** 데스크톱 FR 1280px, 데스크톱 EN 플랫폼(Windows) 1280px, 모바일 FR 390px, 모바일 EN 플랫폼(Android) 390px.

### 4. 연결한 곳
README 첫머리, `PROJECT_OVERVIEW.en.md`, `PROJECT_OVERVIEW.fr.md`, 저장소 Website 항목(`gh repo edit --homepage`), ARCHITECTURE의 CI 표, ROADMAP, AI_WORKFLOW, 이 문서. workflow 개수를 6 → 7로 고쳤다(README, 소개 문서, 시연 페이지, Case Study).

### 5. 미실행·한계
- Safari·Firefox, 실제 휴대폰에서 공개 URL 열기: 미실행. Chrome(headless와 앱 내장 브라우저)만 확인했다.
- GitHub Pages CDN 캐시(`max-age=600`)가 있어, 다음 배포 후 최대 10분 동안 이전 버전이 보일 수 있다.
- 검색 엔진 노출, 접속 통계: 설정하지 않음.

## 2026-12-13 — TASK 014-D-2: 공개 시연 페이지 UI/UX 개선 (Issue #33)

공개 URL: <https://jesuisj.github.io/metro-pocket/> · commit `e55f05b`(개선), `08bb75a`(로딩 중 흐리게). 각 push 전 `sh scripts/secret-scan.sh` → `SECRET SCAN: CLEAN`, 종료 코드 0 확인 후 별도 단계로 push했다.
**구분:** 아래는 구현과 자동·직접 검증 결과다. PO의 최종 디자인 승인은 아직이다.

### 1. 수정 전 재현 (공개 페이지와 같은 코드, commit `1871d37`)
- **모바일 비교표:** 390px에서 플랫폼 열이 약 20px로 줄어 글자가 한 줄에 1~2자씩 세로로 쌓였다("Swift · SwiftUI"가 10줄).
  - 원인: 첫 열(`white-space: nowrap`)이 너비를 차지했고, 본문 전체의 `overflow-wrap: anywhere`가 나머지 칸을 한 글자 폭까지 줄였다.
- **Mochi:**
  - 데스크톱: 왼쪽 LCD 상자 + 오른쪽 그림 4개 구조. Windows 그림만 다음 줄로 밀렸다.
  - 그림 비율이 0.45~0.84로 제각각이라 틀 높이와 설명 위치가 모두 달랐다.
  - 모바일에서는 상태 문구 길이에 따라 섹션 높이가 약 25px씩 바뀌어 그림이 움직였다.
- **Concept D:** 가로형(1.6), 세로형(0.46), 중간(0.7) 그림이 원래 비율대로 한 줄에 놓여 설명 위치가 세 군데로 흩어졌다.
- **GitHub 링크:** 페이지 맨 아래 한 줄과 본문 중간 링크에만 있었다.

### 2. 변경
- **한국어(FR/EN/KO):**
  - 텍스트 블록 152개, 대체 텍스트 27개, Mochi 문구 6개, 확대 보기 버튼 이름, 탭 제목을 번역했다.
  - 한국어는 이 페이지에만 있다고 첫 화면 안내에 적었다.
  - 앱은 FR/EN이므로 한국어 모드에서는 실제 영어 스크린샷을 보여 준다. 한국어 앱 화면은 만들지 않았다.
  - 글꼴은 각 OS의 한글 시스템 글꼴을 쓴다(Apple SD Gothic Neo, Malgun Gothic, Noto Sans CJK KR). 새 글꼴 파일·라이선스·배포 파일 추가가 없다.
  - 한국어는 단어 단위로 줄바꿈한다(`word-break: keep-all`).
  - 기본 언어 정책은 그대로다: 주소의 `?lang=`, 저장된 선택, 브라우저 언어 fr이면 FR, 그 밖은 EN. 한국어는 직접 고르면 다음 방문에도 유지된다.
- **GitHub:**
  - 헤더 언어 버튼 옆에 아이콘+텍스트 링크를 두었다.
  - 첫 화면 LCD 안에 "GitHub에서 프로젝트 보기" 버튼을 넣었다.
  - 맨 아래에 문서 목록(GitHub, FR/EN 소개, AI Case Study, TEST_REPORT, README)을 만들고, 메뉴에 "문서" 항목을 추가했다.
  - 모바일에서도 메뉴 안에 숨기지 않는다.
- **표:**
  - 640px 이하에서는 한 행이 카드 하나가 된다. 비교표는 플랫폼 이름 + 값, 테스트 표는 항목 이름 위에 값.
  - 데스크톱은 첫 열 24%로 고정하고 모든 칸을 왼쪽 정렬했다.
- **스크린샷 틀:**
  - 갤러리마다 같은 모양의 틀을 쓰고, 그림은 `object-fit: contain`으로 넣는다(늘이거나 자르지 않음).
  - Concept D: 데스크톱 시안을 크게 먼저, 이어서 세로형 두 개를 같은 높이로. 모바일에서는 위에서 아래 순서.
  - Mochi: 상태 버튼 6개 같은 폭(데스크톱 6열, 태블릿 3열, 모바일 2열), LCD 상자는 가장 긴 상태 문구 높이로 고정, 그림은 같은 틀 4개(데스크톱 4열, 모바일 2열).
- **공개 사이트에서 찾은 추가 문제 — 수정함:** 실제 네트워크에서는 상태·언어를 바꾸면 새 그림이 도착하기 전까지 이전 그림이 그대로 보였다. 이제 로딩 중에는 이전 그림을 흐리게 표시한다.

### 3. 자동 검사 — `sh scripts/test-demo-page.sh` 41 → 70개
- 기존 41개는 그대로 두었다. 너비별 가로 스크롤 검사는 FR+EN → FR+EN+KO로 넓혔다.
- 추가 검사:
  - 한국어: KO 블록 수 = FR 블록 수, 대체 텍스트 3개 언어, 한국어 전환, 한국어 모드에서 FR/EN 블록 숨김, 영어 스크린샷과 한국어 대체 텍스트, 한글 글꼴·줄바꿈, "이 페이지에만" 안내, 언어 선택 유지, 한국어 확대 보기 설명
  - 링크: GitHub 링크 세 곳, 문서 목록 5개, 외부 링크는 이 저장소뿐
  - 너비 5개 × 3개 언어: GitHub 링크가 첫 화면에 보임, 표에서 글자가 세로로 쌓이지 않음(한 줄 5자 미만 금지)과 13px 이상, 스크린샷 틀의 행별 위치·높이·설명 위치 일치와 `object-fit: contain`
  - Mochi: 6개 상태 × 3개 언어에서 그림 위치가 움직이지 않음
  - 로딩 중 흐리게 표시
- 실행 결과:

| 대상 | 결과 |
|---|---|
| 원본 `docs/demo/index.html` | 70/70 |
| 로컬 빌드 사이트(`site`) | 70/70 |
| 공개 URL(`url`) | 70/70, 종료 코드 0 |

- **새 검사가 실제로 결함을 잡는지 확인:**
  - 수정 전 페이지에서: 표 검사 FAIL(320·390·768px), 틀 검사 FAIL(모든 너비), Mochi 이동 FAIL(320·390px)
  - 수정 후: 모두 PASS
  - 흐리게 표시 검사: 직전 버전 FAIL → 수정 후 PASS

### 4. 언어 전환 직후 확대 보기 회귀 검사 — 수정 전 실패 재현 성공
- 이전 기록: 로컬에서는 수정 전에도 통과해서 결함을 잡지 못했다(TASK 014-D).
- 조사 결과: headless Chrome은 페이지를 읽는 동안 HTML에 적힌 프랑스어 그림을 미리 받아 둔다. 그래서 새 페이지를 열어도, 검사를 맨 앞으로 옮겨도 그림이 이미 캐시에 있어 즉시 바뀌었다(file, 로컬 HTTP 모두 확인).
- 해결: 검사에서 프랑스어 그림 주소에 한 번도 받지 않은 주소(`?t=시각`)를 붙여 진짜로 처음 받는 그림을 만든다.
- 결과:

| 실행 환경 | 수정 전 코드(`currentSrc`) | 수정 후 코드 |
|---|---|---|
| file | FAIL(영어 그림 `home-en-regular`) | PASS |
| 로컬 HTTP | FAIL | PASS |

- 한계: 페이지 데이터(그림 주소)를 검사 쪽에서 바꿔 상황을 만든다. 사용자의 느린 네트워크 자체를 흉내 낸 것은 아니다.

### 5. 배포와 공개 URL
- **CI:**

| commit | pages | secrets |
|---|---|---|
| `e55f05b` | run 49129627336, build·deploy success | run 49129627311 success |
| `08bb75a` | run 49130037799, build·deploy success | run 49130037765 success |

  - 다른 플랫폼 CI는 실행되지 않았다.
- **배포 파일:** 67개, 이전과 같다(한글은 시스템 글꼴이라 추가 파일 없음). 공개 파일 SHA-256이 로컬 빌드와 67/67 같다.
- **비공개 경로:** CAREER_KIT.md, .env, .git/config, README.md, CLAUDE.md, tests, scripts, `docs/demo/screenshots` 모두 404.
- **링크:** GitHub 저장소와 문서 6개 모두 200(`curl -L`).
- **실제 브라우저(앱 내장 브라우저, `https://jesuisj.github.io`):**
  - 1024px 한국어: 이미지 31/31, 외부 요청 0, 오류 0, GitHub 링크 위치 상단 51px·첫 화면 228px
  - 375px 모바일: 가로 스크롤 없음, Mochi 6개 상태에서 섹션 높이 1230px로 동일, 4개 틀 높이 258px로 동일
  - 로딩 중 4개 그림 흐리게 → 로딩 후 정상 표시
  - 새로고침 후 한국어 유지
- **스크린샷:** 수정 전/후 비교(데스크톱, 모바일), 한국어 페이지. 커밋한 페이지 스크린샷은 `docs/demo/screenshots/` 10장(새 레이아웃으로 다시 찍었고, `desktop-ko`, `desktop-fr-design`, `mobile-ko-mochi`, `mobile-fr-compare` 추가).

### 6. 미실행·한계
- Safari·Firefox, 실제 iPhone·Android 휴대폰: 미실행. Chrome(headless, 앱 내장 브라우저의 모바일 크기 흉내)만 확인했다.
- Windows·Android에서 한글 시스템 글꼴이 실제로 어떻게 보이는지는 확인하지 못했다(Mac에서만 확인).
- 한국어 번역은 Claude가 작성했다. 원어민 검토는 PO 재검수에 맡긴다.
- 화면 낭독기로 표 카드 읽기: 미실행.

## 2026-12-13 — TASK 014-D-2 추가 수정: Mochi 섹션 Linux 누락 (Issue #33)

commit `c94561b`. push 전 `sh scripts/secret-scan.sh` → `SECRET SCAN: CLEAN`, 종료 코드 0 확인 후 별도 단계로 push했다.
**구분:** 아래는 구현과 자동·직접 검증 결과다. PO의 최종 승인은 아직이다.

### 1. 원인
- Mochi 그림 목록(HTML의 `#stGallery`와 JS의 `STATE_SRC`)에 Linux 항목이 처음부터 없었다. TASK 014-B에서 섹션을 만들 때 상태별 그림이 준비된 4개 플랫폼만 넣었다.
- Linux는 6개 상태 중 RUN·MISSED·UNKNOWN(FR, 창 전체)과 READY(기본 화면) 그림만 커밋되어 있었다. IDLE·DEADLINE_PASSED는 없었다.
- 기존 검사도 플랫폼 목록을 `['macos','ios','android','windows']`로 직접 적어 두었다. 그래서 Linux가 빠져도 통과했다.

### 2. 수정
- **그림:** 기존 Linux 개발 환경(`sh scripts/linux-env.sh run`, Docker Ubuntu 24.04, 이미 있던 이미지 사용, 새 설치 없음)에서 실제 Linux GTK 4 앱을 실행했다.
  - 실행 옵션: `--scenario=<상태> --pause --no-animation --lang=en --size=1000x720`. 6개 상태를 각각 열었다.
  - 앱 테스트 로그로 `mochi=<상태>`를 확인한 뒤 창을 `xwd`로 캡처했다.
  - 앱 테스트 로그의 `lcd-device` 위치로 LCD 영역만 잘랐다. Windows 그림과 같은 방식이다.
  - 결과: `docs/review/linux/screenshots/mochi-<상태>.png` 6장. 가짜 화면이나 수정한 화면은 없다.
  - MISSED는 앱 자체의 넓은 알림 배치 때문에 그림이 가로로 넓다(518×440). 틀 안에 그대로 맞춰 넣었다.
- **페이지:**
  - Mochi에 Linux 칸을 Android와 Windows 사이에 넣었다. 플랫폼 탭 순서와 같다.
  - 열 수: 데스크톱 5열. 900px 이하에서는 2열이고, 다섯 번째 칸은 같은 크기로 가운데 정렬한다.
  - 틀 비율(3:5), 간격, 설명 위치는 기존과 같다.
  - 소개 문장 "네 가지 앱"을 "다섯 개의 앱 모두"로 바꿨다(FR/EN/KO). 출처 설명에 Linux를 추가했다.
- 네이티브 앱 코드는 바꾸지 않았다. 커밋한 페이지 스크린샷 중 Mochi가 나오는 2장(`desktop-fr-mochi`, `mobile-ko-mochi`)만 다시 찍었다.

### 3. 자동 검사 — 70 → 76개
- 플랫폼 목록을 페이지의 플랫폼 탭에서 읽는다. 탭에 있는 플랫폼이 Mochi에 없으면 실패한다.
- 추가하거나 강화한 검사:
  - 그림 로딩 검사: 상태 6개 × 탭의 플랫폼 5개의 그림이 모두 로딩된다. 그림 경로가 없으면 실패한다(기존 검사 강화).
  - 상태 전환 검사: 4장 → 5장(기존 검사 강화).
  - 새 검사: 6개 상태 × FR/EN/KO에서 Mochi 플랫폼 순서·이름이 탭과 같고, 그림과 대체 텍스트가 선택한 상태와 맞는다.
  - 새 검사: 320·390·768·1280·1440px × FR/EN/KO에서 5개 칸이 모두 화면 안에 보이고 틀 크기가 같다.
- 결과:

| 대상 | 결과 |
|---|---|
| 원본 | 76/76 |
| 로컬 빌드 사이트 | 76/76 |
| 공개 URL | 76/76, 종료 코드 0 |

- **수정 전 페이지(`52ab570`)에 새 검사를 실행한 결과:** 8개 FAIL. 그림 로딩(Linux 상태 그림 없음), 5장 전환, 5개 플랫폼 표시, 너비별 5개.
- 기존 검사는 삭제하거나 약하게 만들지 않았다.

### 4. 배포와 공개 URL
- **CI:** pages run 49165763154(build·deploy success), secrets run 49165763035(success). 다른 플랫폼 CI는 실행되지 않았다.
- **배포 파일:** 67 → 73개(Linux 그림 6장 추가). 허용 목록 방식은 그대로다(페이지가 참조하는 파일만 복사). 공개 파일 SHA-256이 로컬 빌드와 73/73 같다.
- **비공개 경로:** CAREER_KIT.md, .env, .git/config, README.md, CLAUDE.md, scripts, tests, `docs/demo/screenshots` 모두 404.
- **실제 브라우저(앱 내장 브라우저, 공개 URL, 한국어):**
  - 1024px: 6개 상태 모두 5개 그림 로딩, 틀 높이 296px로 동일, 외부 요청 0, 가로 스크롤 없음
  - 375px: 6개 상태 모두 5개 그림 155×258px로 동일, Windows 칸 가운데 정렬, 가로 스크롤 없음

### 5. 미실행·한계
- Safari·Firefox, 실제 휴대폰: 미실행(이전과 같음).
- Linux 그림은 영어 화면이다. 다른 플랫폼과 마찬가지로 상태 그림은 언어를 바꿔도 같은 그림을 쓴다.

## 2026-12-15 — FINAL CLOSEOUT: 감사 후속 문서 정리 (FINAL-A~E)

**구분:** 문서와 GitHub 관리만 정리했다. 앱 코드, 공개 시연 페이지, 배포는 바꾸지 않았다. PRIM 작업은 계속 보류다.

### 1. 클라우드 작업 인계
- **확인한 내용:**
  - 클라우드 세션의 커밋 `2fef9c4`(브랜치 `claude/funny-thompson-cxzbg5`)는 원격에 push되지 않았다. 원격 브랜치 목록과 로컬 객체에 없다.
  - 인계 파일 5개(FINAL_CLOSEOUT_HANDOVER.md, Git bundle, SHA-256 등)는 허용 범위(Downloads에서 이름 확인, 프로젝트 폴더)에서 찾지 못했다.
  - 클라우드 세션 기록도 이 Mac의 세션 목록·검색에서 찾지 못했다.
- **결과:** **클라우드 커밋은 복구하지 못했다.** 사용자 지시에 따라 FINAL PROJECT AUDIT 결과를 근거로 같은 범위의 문서 수정을 Mac에서 다시 작성했다. 클라우드 수정 내용과 글자 단위로 같다는 보장은 없다.
- 로컬 시작 상태: main = origin/main = `1587cf0`, 커밋하지 않은 변경 없음.

### 2. 문서 정정
- **ROADMAP:**
  - TASK 014-D-2 최종 승인(사용자 검수 3/3 PASS, 디자인·FR/EN/KO 승인)을 반영했다.
  - 11/28·11/29 계획의 미체크 항목(Android·Linux·Windows 구현, Actions, README 등)을 실제 완료 TASK와 연결했다. 시연 영상은 만들지 않았다고 적었다.
  - TASK 010-D 줄의 오래된 "#18 In Progress"를 이후 상태(#18 Done, 실제 PC 검수는 #26)로 정정했다.
  - TASK 012-C·012-D 내용을 적었다. TASK 013·014-E는 저장소와 작업 기록 어디에도 정의가 없어 "내용 미정의, 사용자 결정 전 보류"로 기록했다. 내용을 지어내지 않았다.
  - 상태표 기준일을 2026-12-15로 바꿨다. 실제 API와 정식 배포는 미완료로 유지했다.
- **Android 테스트 표기(README, PROJECT_OVERVIEW FR·EN, ROADMAP 상태표):**

| 검사 | 실행 위치 | 결과 |
|---|---|---|
| core 테스트 66개 | 로컬·CI | 통과 |
| UI 테스트 9개 | 로컬 에뮬레이터만(CI는 컴파일만) | 9/9 |
| 실행 검사 40항목 | 로컬만 | 40/40, 3회 연속 |
| 빌드·APK 검사 9항목 | CI(`android.yml`) | 9/9 |

  - 이전 표기 "CI 9/9"는 UI 테스트가 CI에서 실행된 것처럼 읽힐 수 있었다.
  - **공개 시연 페이지(`docs/demo/index.html` 테스트 표)에는 같은 "CI 9/9" 표기가 그대로 남아 있다.** 이번 지시에 따라 페이지 수정과 재배포는 하지 않았다.
- **TASK011_QUALITY_AUDIT Q-07:** TASK 011-E에서 추가한 Linux 접근성 이름 자동 검사를 반영했다. 실제 화면 낭독기는 모든 플랫폼에서 미검증으로 유지했다.
- **AI_CASE_STUDY:**
  - 커밋 수를 시점별로 적었다. 실제 Git 기록과 대조한 결과:

| 기준 시점 | 커밋 수 |
|---|---|
| 2026-12-12 `1871d37`(TASK 014-D 완료) | 74 |
| 2026-12-13 `1587cf0`(감사 시점) | 79 |

  - 클라우드 보고의 74개는 12-12까지, 감사의 79개는 12-13까지 기준이라 숫자가 달랐다. merge 커밋은 없다.
  - 후속 절(17)을 추가했다: Pages 공개, 사용자 검수와 개선, Mochi Linux 누락 수정, 확대 보기 회귀 검사 개선, 최종 승인, 최종 감사.

### 3. 비밀정보 검사와 push (Mac)
- `sh scripts/secret-scan.sh` → `SECRET SCAN: CLEAN`, 종료 코드 0. 검사 규칙은 바꾸지 않았다.
- 클라우드에서 보고된 오탐(root, vm, noreply@anthropic.com)은 Mac에서 나오지 않았다.
  - 이 Mac 커밋의 작성자는 noreply 주소이고, `Co-Authored-By` 줄은 이전 커밋과 같은 형식이다.
  - 클라우드 커밋의 작성자 정보는 확인할 수 없어 원인은 미확정이다.
- push: `1587cf0..5bbcb76` → origin/main = `5bbcb76`. 문서 변경이라 `secrets` workflow만 실행됐다(run 49459017009 success). 플랫폼 CI와 pages는 실행되지 않았다.

### 4. Issue·Project
- **#33:** 사용자 최종 검수 3/3 PASS와 검증 증거를 댓글로 남기고 Closed. Project Done.
- **#26:** 종료하지 않았다. 실제 Windows PC가 없어 `status: blocked` 라벨을 달고 Project Blocked로 바꿨다. AI 자동 검증 승인은 유지한다.
  - 검수용 ZIP artifact 만료일(2026-12-15에 GitHub API로 확인):

| 빌드 | 만료 |
|---|---|
| 검수 안내 기준 빌드 run 48691726706 | 2026-12-25 01:48 UTC |
| 최신 빌드 run 49004255854 | 2026-12-26 17:43 UTC |

  - ZIP은 재생성하지 않았다.
- **#21·#22·#23:** Blocked 유지. #32 Done 유지.

### 5. Dependabot
- **Dependabot alerts를 켰다:** `PUT /repos/JesuisJ/metro-pocket/vulnerability-alerts` → 204, 확인 요청 → 204(켜짐).
- **바꾸지 않은 것:** 자동 보안 업데이트(`dependabot_security_updates`)는 계속 disabled다. 버전 업데이트 설정 파일(`.github/dependabot.yml`)도 없다. 패키지 버전은 바꾸지 않았다.
- **확인 시점의 경고: 0건.**
- **감시 범위의 한계:** GitHub 의존성 그래프가 인식한 것은 7개다.
  - 인식됨: GitHub Actions 5개(SHA 고정), Windows `Microsoft.WindowsAppSDK.WinUI 2.7.2`, 저장소 자체
  - 인식되지 않음: Android Gradle 의존성(`activity-compose 1.13.0`, `compose-bom 2026.11.01`, 테스트 라이브러리). Gradle Kotlin DSL은 정적 분석 대상이 아니라 감시되지 않는다.
  - 해당 없음: Swift 패키지(외부 의존성 없음), Linux(Ubuntu 시스템 패키지, 저장소 밖)
  - 따라서 "경고 0건"은 인식된 의존성에 대해서만 뜻이 있다.

### 6. 최종 상태
- **DEMO 버전 개발을 일시 종료한다.** 사용자 최종 승인을 받았다(시연 페이지 3/3 PASS, 디자인과 FR/EN/KO).
- **미완료로 유지하는 것:**
  - 실제 교통 데이터(PRIM, #21·#22·#23)
  - 정식 배포와 코드 서명
  - 실제 기기 검수(macOS 외), Windows 실제 PC(#26)
  - 화면 낭독기 검증
  - TASK 012-C·012-D·013·014-E
- **이번에 하지 않은 것:** 시연 페이지의 Android 표기 정정과 재배포(지시에 따라 보류).

## 2026-12-15 — TASK 015: Mac 없이 동작하는 CI/CD (Issue #34~#40)

모든 run은 공개 저장소의 무료 표준 GitHub-hosted runner에서 실행했다. 링크 형식: `https://github.com/JesuisJ/metro-pocket/actions/runs/<run>`.

### 015-B 비밀정보 검사 — 클라우드 오탐과 우회 방지 (#34, PR #41)
| 검사 | 환경 | 결과 |
|---|---|---|
| 이전 검사기 | 실제 클라우드 컨테이너(root, vm) | ❌ FAILED (일반 값 오탐) |
| 새 검사기 | 실제 클라우드 컨테이너 | ✅ CLEAN |
| self-test | Mac | ✅ 29/29 |
| self-test | GitHub runner | ✅ 28 + SKIP 1(가짜 `GITHUB_ACTIONS` 사례는 실제 runner에서 해당 없음) |
| `MP_SCAN_SELFTEST`를 실제 저장소에서 사용 | Mac | ✅ exit 3, `SECRET SCAN: FAILED` |
| 클라우드 세션 쓰기 | 클라우드 | ❌ push·Issue 댓글 403 (Claude GitHub App 미연결, 우회하지 않음) |

### 015-C Android 에뮬레이터 CI (#35, PR #44)
| 검사 | run | 결과 |
|---|---|---|
| 의도적 실패(`task-015c-intentional-fail`, 병합 안 함) | 49469909523 | ✅ 실패 검출: `demoClockPauseResumeAndRestart` → `ANDROID TESTS: FAILED` |
| 연속 3회(attempt 1·2·3) | 49476396003 | ✅ 3/3: UI 9/9, 실행 검사 39/39, 부팅 18~30초 |

### 015-D Linux·시연 페이지·Pages·의존성 (#36, PR #42·#43)
| 검사 | run | 결과 |
|---|---|---|
| Linux 전체 GUI(headless Xvfb) | 49466763927 | ✅ 109/109 |
| 시연 페이지(Ubuntu Chrome) | `demo-page` | ✅ 76/76 |
| Pages 트리거(스크린샷만 바뀐 시험 브랜치, 병합 안 함) | 49468526090 | ✅ 빌드 76/76, 배포는 환경 보호 규칙으로 거부(main만 허용) |
| main Pages 배포 | 49476540051 | ✅ 76/76 → 배포 성공, 공개 URL 76/76 |
| Android 의존성 제출(main) | 49475949316 | ✅ 패키지 182개 제출, Dependabot 경고 0건 |

### 015-E quality gate와 main ruleset (#37, PR #45)
| 검사 | PR / run | 결과 |
|---|---|---|
| Linux 이미지 경로를 깨뜨림 | #46 / 49482497735 | ✅ demo 실패 → gate FAILED |
| 문서만 변경 | #47 / 49482505264 | ✅ 모든 영역 skipped → gate PASSED |
| 실행 중 취소 | #48 / 49482516083 | ✅ demo cancelled → gate FAILED |
| 전체 영역 실행 | #45 / 49486237063 | ✅ 13개 job 모두 success, gate success |
| main 직접 push | — | ✅ 거부: `GH013 … Changes must be made through a pull request` |
| 실패 PR 병합 시도 | #50 | ✅ `BLOCKED`, `the base branch policy prohibits the merge`, 우회 주체 0 |

### 015-F 5개 플랫폼 테스트 artifact (#38, PR #49)
| 검사 | run | 결과 |
|---|---|---|
| PR #49 최종 | 49502826480 | ✅ 모든 job success, artifact 5개(PR, 3일 보관) |
| main(병합 commit `32dabb2`) | 49520283752 (attempt 2) | ✅ 14개 job 모두 success, gate success, artifact 5개 |

main artifact를 내려받아 `ARTIFACT-INFO.txt`의 SHA-256과 실제 파일을 비교했다(Mac `shasum -a 256`).

| 플랫폼 | 파일 | 크기 | SHA-256 일치 | 보관 |
|---|---|---|---|---|
| macOS | `MetroPocket-macos.zip` | 0.6 MiB | ✅ | 14일 |
| iOS | `MetroPocketiOS-simulator.zip` (arm64 시뮬레이터) | 1.0 MiB | ✅ | 14일 |
| Android | `MetroPocket-android-debug.apk` | 9.3 MiB | ✅ | 14일 |
| Linux | `metro-pocket-linux-x86_64.tar.gz` | 0.2 MiB | ✅ | 14일 |
| Windows | `MetroPocket-win-x64.zip` | 65.6 MiB | ✅ (`.sha256` 파일과도 일치) | 14일 |

**CI에서 고친 문제(앱 결함 아님, 테스트 기준 유지):**
- Maven Central HTTP 429 → 0개 테스트 실행(main run 49491583375): runner 전용 미러와 다운로드 재시도
- 에뮬레이터 System UI ANR: 에뮬레이터 1회 재부팅
- iOS 시뮬레이터 Home 입력 누락(state 4): Home 1회 재입력, 배경 검사 유지. 실패 시 `.xcresult` 보관
- Windows `ARTIFACT-INFO.txt` 줄바꿈이 CRLF → LF로 통일(015-H)
- iOS 위치 스위치 탭 누락(PR #52 run 49530297023): 실패 시점 UI 계층에서 스위치 값이 1로 남아 있었다(키보드가 닫히는 중 입력 유실). 키보드가 사라질 때까지 기다린 뒤 탭하고, 값이 바뀌지 않았을 때만 1회 재탭. 수동 입력란이 나타나야 한다는 검사는 유지. 로컬 시뮬레이터 7/7 통과

- iOS 실패 시 첨부 파일 이름에 `"`가 있어(``Debug description for `"settings-manual" TextField`.txt``) 스크린샷 업로드 전체가 실패(PR #52 run 49530297023): `scripts/test-ios-ui.sh`가 내보낸 이름에서 `" : < > | * ? / \`와 줄바꿈을 `_`로 바꾸고, 같은 이름은 `-2`를 붙여 둘 다 보관. 금지 문자 7종·줄바꿈·충돌을 가짜 manifest로 시험해 금지 문자 0개 확인

- PR #52 run 49540059774(`5a5b2af`): iOS 2개·Android 1개 실패. 앱 코드는 바뀌지 않았고, 원인은 시험 도구의 입력 처리였다. 판정 기준은 그대로 두었다.
  - iOS `testKeyboardDoesNotCoverTheField`: `5a5b2af`의 재탭(3초 안에 값이 안 바뀌면 다시 탭)이 느린 runner에서 늦게 반영된 첫 탭 뒤에 스위치를 다시 켰다. → 스위치가 여전히 "1"(켜짐)이고 수동 입력칸이 10초 동안 없을 때만 다시 탭한다. 한 번의 변경에 두 번 탭하지 않는다.
  - iOS 재진입 5: 아이콘을 탭한 뒤 15초 동안 앱이 살아 있는 배경 상태(state 3)였다. Home 입력 누락(015-F)과 같은 종류다. → 앱이 배경에서 살아 있을 때만 아이콘을 한 번 더 탭한다. 종료(state 1)되었거나 그래도 앞으로 오지 않으면 실패다.
  - Android "입력한 글자가 모두 들어감": `adb input text` 키 이벤트 유실. → 10초 뒤에도 글자가 다 없으면 현재 값을 로그에 남기고, 칸을 지운 뒤 한 번 다시 입력한다. 이어지는 재실행 5회 실패는 주소가 저장되지 않아 생긴 연쇄 실패였다. 실패한 UI 테스트 이름도 이제 job 로그에 바로 나온다(이번에는 artifact에만 있어 클라우드에서 볼 수 없었다).

**GitHub 측 장애(코드 변경 없음, 재실행으로 확인):**
- main push run 49506801698: job 0개로 실패. 주석: `Internal server error` → 같은 commit을 `workflow_dispatch`로 다시 실행(49520283752)
- 49520283752 iOS job: `The job was not acquired by Runner of type hosted even after multiple attempts`(macOS arm64 용량 부족) → 실패 job만 재실행

### 015-G 클라우드 세션 전체 주기 (#39) — **완료**
모든 단계를 Claude Code Cloud 세션(`anthropic_cloud`, Mac 미연결)에서 실행했다. 병합은 PO가 휴대폰 GitHub 앱에서 했다.

| 기능 | 결과 | 근거 |
|---|---|---|
| Actions run·로그 읽기 | ✅ | 클라우드에서 `gh api` REST로 run·job·로그 조회 |
| 비밀정보 검사(클라우드) | ✅ | push 전마다 `SECRET SCAN: CLEAN`, exit 0 |
| `claude/*` push | 처음 ❌ → ✅ | 처음 2회 HTTP 403 `Claude doesn't have GitHub access to JesuisJ/metro-pocket`. PO가 App 연결 후 같은 명령이 `[new branch]` |
| Issue 댓글 | 처음 ❌ → ✅ | 처음 403 `Resource not accessible by integration`, 연결 후 #39에 결과 댓글 |
| PR 생성 | ✅ | PR #51 |
| 실패 PR 병합 차단 | ✅ | 아래 run 49528833413, `mergeable_state` = `blocked` |
| 수정·재검사 | ✅ | run 49529086769, `mergeable_state` = `clean` |
| 휴대폰 병합 | ✅ | PO가 Squash and merge → main `4728723` (파일 1개 +1 −1) |

- 403은 두 번 모두 우회하지 않았다(REST로 ref·파일을 만드는 등 다른 쓰기 경로 시도 없음).
- **변경:** `docs/demo/index.html` Android 행 문구 6개를 015-C 이후 사실(CI 에뮬레이터 UI 9 + 검사 39, 로컬 40)로 정정. 태그·속성·디자인 변경 없음.
- **의도적 실패(커밋 `1880111`):** KO "최근 결과" span 삭제 → run 49528833413: `demo / page` ❌, `quality gate` ❌
  ```
  FAIL every French text block has a Korean twin — fr=152 ko=151
  PASS: 75  FAIL: 1
  ```
- **수정(커밋 `172ce69`):** KO span 복원. 클라우드 Chromium으로 `scripts/test-demo-page.sh` → PASS 76, FAIL 0 → run 49529086769 모든 실행 job success.
- Squash 병합이라 의도적 실패 커밋은 main 이력에 없다.
- **main 병합 후:** push ci 49529807160 success(문서 변경이라 플랫폼 영역 skipped). pages 49529807154: 빌드 사이트 73개 파일, 검사 PASS 76·FAIL 0 → 배포 success, 배포 기록 sha `4728723`.

### 015-H 병합 commit `4728723` 5개 플랫폼 전체 검증
- `ci` 수동 실행(workflow_dispatch) run 49530113694. 015-G 병합 run은 변경 범위 밖이라 플랫폼 job이 skipped였기 때문에 따로 실행했다.
  - attempt 1: macOS job만 `cancelled`. 주석 `The job was not acquired by Runner of type hosted even after multiple attempts`(macOS arm64 용량 부족) → gate FAILED. 코드 문제가 아니라 실패 job만 재실행.
  - attempt 2: 13개 job 모두 success, `QUALITY GATE: PASSED`(secrets·shared·apple·android·linux·windows·demo 모두 needed·success).

| 플랫폼 | 회귀 테스트(같은 job 로그) | 파일 | SHA-256 (`ARTIFACT-INFO.txt`) |
|---|---|---|---|
| macOS | `swift test` 79개(12 suites), `.app` codesign 확인 | `MetroPocket-macos.zip` 616,725 B | `fdc222d58fa966fc6608b0b4c2a472d14423cb54d37ceca070864f4cd74d4724` |
| iOS | XCUITest 7개 실패 0 (iPhone 16 Pro) | `MetroPocketiOS-simulator.zip` 1,029,303 B | `8a3d7eaeda97c75aecb64035bc5b4203e0c642e21dab2c7008d80811bb7a3eba` |
| Android | core 66, UI 9/9, 실행 검사 39 PASS·0 FAIL | `MetroPocket-android-debug.apk` 10,131,914 B | `c882d8cf107eb14abe7b2987da0cbda7b7432b575c9dbeaf33c2f1e97e26d564` |
| Linux | ctest 3개 시간대 100%, 앱 검사 109/109 | `metro-pocket-linux-x86_64.tar.gz` 219,492 B | `ac11a09b8721494bbe2575460e39fe2b1592e82d3fda2c6042fb65fe785bcf3d` |
| Windows | 공통 로직 78/78, UI PROBE 215·실패 0, GUI 3/3 | `MetroPocket-win-x64.zip` 68,797,069 B | `142b5ac62c49c379bb874d24b0c0c0e93070a60ed338c63e87219e5cc5b798de` |

- artifact 이름 `metro-pocket-<platform>-main-4728723c…`, 14일 보관.
- 클라우드 세션은 네트워크 정책상 artifact 다운로드 호스트와 `jesuisj.github.io`에 접근하지 못했다(권한 확대 안 함). 그래서 이 표의 SHA-256은 빌드 job이 기록한 값이고, 파일을 받아 다시 계산하지는 않았다. 공개 페이지는 배포 기록과 배포 전 검사로 확인했다.

### 015-H 최종: PR #52 병합과 main 검증 (2026-12-15)
- **PR #52 마지막 검증:** run 49546273812(`ff550f6`)에서 iOS XCUITest 7/7(실패 0)이 통과했고, Android는 UI 9/9·`ANDROID TESTS: ALL PASSED`(입력 재시도 없이 첫 입력에 통과)였다. macOS job은 runner를 할당받지 못해 `cancelled`됐다(`not acquired by Runner`). 실패 job만 1회 재실행해 success, gate success, `mergeable_state` = `clean`이었다.
- **병합:** PO 위임에 따라 Claude가 Squash and merge로 병합했다 → main `714733a`.
- **main push CI:** run 49554643412. `ci-artifact-info.py`가 바뀌어 모든 영역이 실행됐다.
  - attempt 1: iOS job만 runner 미할당으로 `cancelled`(step 0개 실행). 나머지 12개 job은 success였다.
  - attempt 2: iOS 7/7 통과, `QUALITY GATE: PASSED`.
- **Pages:** run 49554642311 success. 빌드 사이트 73개 파일을 검사해 PASS 76·FAIL 0이었고, 배포 기록 `714733a` 상태는 success다.

| 플랫폼 | 파일 | 크기 | SHA-256 (`ARTIFACT-INFO.txt`) |
|---|---|---|---|
| macOS | `MetroPocket-macos.zip` | 616,725 B | `02f4ac1c378f0255d0dd0b3cfdc4f53668a72722c8c520ecfe0d75c7c3082b29` |
| iOS 시뮬레이터 | `MetroPocketiOS-simulator.zip` | 1,029,303 B | `c6a6b1f53efe49a64aa4e593e80367adb17c3d204379f4416a3f2377fcfc9a0a` |
| Android | `MetroPocket-android-debug.apk` | 10,131,914 B | `4366643cb9e06d0309721eae92ce83262f38f42116ed0447dfedb59f00ecb616` |
| Linux | `metro-pocket-linux-x86_64.tar.gz` | 220,095 B | `96d928153a9967e2635bb87ea8f155b6de111f3fe6943316007f09e4c92ad195` |
| Windows | `MetroPocket-win-x64.zip` | 68,797,059 B | `97196765d88829d07748a13da4c1cfb15bc6c4685e3dee1de09be601fe21e430` |

- artifact 이름은 `metro-pocket-<platform>-main-714733a…`이고, 5개 모두 14일 보관(만료 2026-12-29)이다.
- **runner 용량 문제:** 오늘 macOS arm64 runner 미할당이 4번 있었다(49530113694 macOS, 49546273812 macOS, 49554643412 iOS, 49520283752 iOS). 모두 코드와 무관했고, 실패 job 1회 재실행으로 통과했다.
- **이 세션에서 확인하지 못한 것:** 클라우드 세션 네트워크가 artifact 다운로드와 공개 URL을 허용하지 않았다(권한 확대 안 함). 그래서 SHA-256은 빌드 job이 기록한 값이고, 파일을 받아 다시 계산하지 않았다. GitHub Project 상태도 바꾸지 못했다. 저장소 밖 API라 세션 정책상 거부되었다(HTTP 403).
