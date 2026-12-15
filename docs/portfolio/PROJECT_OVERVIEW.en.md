# Métro Pocket — Project overview (English)

> **Status (12 Dec 2026): working DEMO.** Five native apps run on fictional timetables. Real Île-de-France Mobilités data (PRIM API) is **not connected yet** — no real request has been made. Every screen shows a DEMO badge.

Métro Pocket is a retro, green-LCD companion app for Paris and Île-de-France. It answers one question late at night: **"How long do I have before I must leave to catch the last ride home?"** A small original pixel monster, *Mochi*, changes its mood as time runs out.

| macOS | Windows |
|---|---|
| <img src="../../apps/macos/snapshots/app-tour/00-start-main.png" alt="macOS app, home screen (DEMO data)" width="420"> | <img src="../review/windows/screenshots/home-en-regular.png" alt="Windows app, home screen (DEMO data)" width="420"> |

| iOS | Android | Linux |
|---|---|---|
| <img src="../../apps/ios/screenshots/uitest/04-home-en.png" alt="iOS app, home screen" width="190"> | <img src="../evidence/android/home-en.png" alt="Android app, home screen" width="190"> | <img src="../evidence/linux/mvp-regular-home-en.png" alt="Linux app, home screen" width="320"> |

All screenshots were taken from the real apps (Mac, iPhone simulator, Android emulator, Ubuntu in Docker, GitHub Actions Windows runner). **Live showcase: <https://jesuisj.github.io/metro-pocket/>** — a static page (FR/EN/KO; Korean exists on this page only, the apps are FR/EN) that works on phone and desktop without installing anything. It is not the app: it shows real app screenshots and DEMO data only. Source: [`docs/demo/index.html`](../demo/index.html), which also works offline.

## 1. Who did what

This is an **AI-assisted product development** project. Roles are kept separate on purpose:

| Role | Responsibilities |
|---|---|
| **Product Owner** (repository owner) | Product idea and requirements, design selection, priorities, permissions (accounts, installs, publishing), acceptance testing of each app. **Does not write the code.** |
| **ChatGPT** | Planning support: first planning documents, task instructions, analysis of reports. |
| **Claude Code** (AI coding agent) | Technical research, architecture, all application code, tests, CI, debugging, Git, GitHub Issues and documentation. |

Decisions taken together (proposal by the AI, decision by the Product Owner) are recorded in [`docs/AI_WORKFLOW.md`](../AI_WORKFLOW.md) (in Korean).

## 2. The problem and the answer

- **Problem:** late at night, knowing *whether* you can still get home and *when* to leave means combining the last metro, transfers, walking time and the switch past midnight. A few minutes off can mean missing the last ride.
- **Answer:**
  - the largest element on screen is the time left before the recommended departure (5-minute margin);
  - the full last route and the next train, with "catchable / tight / too late";
  - `+1` marks times after midnight;
  - anything unverified becomes the **UNKNOWN** state instead of a guess.

## 3. Five native apps, no shared UI

| Platform | Language · UI | Where it was run | Acceptance |
|---|---|---|---|
| macOS | Swift · SwiftUI | Real Mac (`.app`) | Approved by the PO (27 Nov 2026) |
| iOS | Swift · SwiftUI (same Swift package as macOS) | iPhone simulator | Approved (5 Dec 2026). Real iPhone not tested |
| Android | Kotlin · Jetpack Compose | Emulator, API 36 | Approved (9 Dec 2026). Real phone not tested |
| Linux | C11 · GTK 4 · CMake | Ubuntu 24.04 in Docker, viewed over VNC | Approved (10 Dec 2026). Real Linux PC not tested |
| Windows | C# · .NET 10 · WinUI 3 | GitHub Actions Windows Server 2025 runner | Automated verification approved (12 Dec 2026). Real PC and visual review pending |

No Flutter, Electron or web view: each UI is written natively. The platforms share **data and rules only** (`shared/`): JSON data contract, 10 DEMO fixtures with expected results, 118 FR/EN translation keys, colour tokens and an independent reference output.

## 4. Features (all on DEMO data)

- 3 screens: Home, Route details, Settings.
- Recommended departure, countdown, next train and catchability, `+1` after midnight, Europe/Paris time zone and daylight-saving changes.
- Mochi's 6 states: `IDLE`, `READY`, `RUN`, `DEADLINE_PASSED`, `MISSED`, `UNKNOWN` — never colour alone, always text and drawing.
- French / English switch.
- Home address and manual departure station saved on the device only.
- 14 DEMO scenarios and a DEMO clock (pause, restart) for review.
- Compact mode: **macOS only**.
- Not built yet: real data, address search, GPS, alternative routes, favourites, notifications.

## 5. Architecture in one paragraph

Each app follows the same layers: **native UI → domain logic → `TransitDataProvider` → DEMO fixtures (now) or PRIM (later)**. Every response carries `source` (`demo` | `prim`) and `fetchedAt`; when the source is DEMO the badge is always visible and cannot be hidden. If PRIM fails later, the app will show an error or stale data state — it will never silently fall back to DEMO data. Details: [`docs/ARCHITECTURE.md`](../ARCHITECTURE.md), real-data design: [`docs/REALTIME_DATA_DESIGN.md`](../REALTIME_DATA_DESIGN.md) (Korean).

## 6. Quality evidence

| Target | Automated checks | Latest result |
|---|---|---|
| Shared resources | Reference sweep (3 time zones), FR/EN keys, colours, fixtures | CI passed |
| macOS | `swift test` 79 + `.app` build | Local and CI passed |
| iOS | XCUITest 7 (real taps and typing, accessibility names) | 7/7 |
| Android | Core 66 (local and CI). CI runs 9 build/APK checks (core tests, debug and test APKs, permissions, shared files) and only compiles the UI tests. The 9 emulator UI tests and the 40-item run check are local only | CI build/APK checks 9/9. Local: UI tests 9/9, run check 40/40 three times in a row |
| Linux | ctest 56 × 3 time zones, ASan/UBSan/Valgrind, negative check, 109 GTK app checks | Local 109/109 three times in a row, CI passed |
| Windows | Core 78 (Windows + Ubuntu, 3 time zones), negative check, 215 GUI checks | CI 215/215 in 3 consecutive passes |

- **Independent reference:** a Python implementation written only from the written rules (without reading the apps' code) computes 9 scenarios minute by minute — 1,359 lines. Swift, Kotlin, C and C# cores must match it line for line. The first comparison found 375 differing lines, all caused by 3 edge cases missing from the specification; they were decided and documented in [`docs/RULES_REFERENCE.md`](../RULES_REFERENCE.md).
- **Negative checks:** new checks are first run on deliberately wrong input (corrupted reference line, unnamed control, fake key) to prove they can fail.
- **7 GitHub Actions workflows** (`shared`, `apple`, `android`, `linux`, `windows`, `secrets`, `pages`) on free standard runners, actions pinned by commit SHA, read-only token.
- Full evidence with run links: [`docs/TEST_REPORT.md`](../TEST_REPORT.md) (Korean). A test that was not run is never reported as passed.

## 7. Privacy and security

- No account, no analytics, no network call in the current apps (Android requests no Internet permission).
- The home address stays on the device (Linux settings file is `0600`); logs never contain places — checked automatically on Linux and Windows.
- Screenshots and tests use fictional addresses only.
- Before every push, `scripts/secret-scan.sh` scans the whole Git history, staged files, text inside committed images and author e-mails. The same scan plus a self-test with a randomly generated fake key runs in CI.
- Planned API key handling: each user's own PRIM key, stored in the OS credential store, never logged, only the last 4 characters displayed.

## 8. How to run

See the [README](../../README.md) (Korean, commands in English). In short: `sh scripts/build-macos-app.sh`, `sh scripts/build-ios-sim.sh`, `sh scripts/android-app.sh run`, `sh scripts/test-linux-app.sh` (Docker), and the `MetroPocket-win-x64` artifact of the `windows` workflow for Windows (unsigned).

## 9. Limitations (honest list)

- No real transit data yet: obtaining the PRIM key is blocked on the provider side (the portal kept reloading); no real API request has been made.
- Only the Mac was tested as real hardware. iOS, Android, Linux and Windows were checked on a simulator, emulator, Docker or CI runner.
- Screen readers (VoiceOver, TalkBack, Orca, Narrator) not tested.
- No code signing, notarisation, store release or Linux package.
- Some Linux/Windows layout details differ from the approved design and await a visual review decision.

## 10. Roadmap

1. PRIM key (Product Owner action) and confirmation of the terms of use.
2. First real check limited to 20 requests, after explicit approval; mapping to the shared contract.
3. PRIM provider on all five platforms with visible errors, caching and stale data.
4. Real-device and screen-reader reviews (Windows PC first).
5. Signed distribution — separate decision. A hardware keychain prototype is a later idea, not started.

---
Code and documents: MIT. Transit data (upcoming) © Île-de-France Mobilités under its own licence. Fonts: SIL OFL 1.1.
