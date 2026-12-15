# Métro Pocket

> **🌐 시연 페이지: <https://jesuisj.github.io/metro-pocket/>** — 설치 없이 모바일·데스크톱 브라우저에서 볼 수 있는 정적 소개 페이지(FR/EN/KO)입니다. 한국어는 이 페이지에만 있고, 앱은 FR/EN입니다. 앱이 아니며, 실제 앱 스크린샷과 가상(DEMO) 데이터만 보여 줍니다.

> 🚧 **개발 중입니다(DEMO).** 5개 OS 네이티브 앱이 모두 **가상 교통 데이터(DEMO)** 로 동작합니다. **실제 교통 데이터(PRIM API)는 아직 연결하지 않았습니다.** 화면에는 항상 DEMO 표시가 나옵니다.

## 프로젝트 소개

Métro Pocket은 파리와 일드프랑스(Île-de-France)에서 **집에 갈 수 있는 마지막 교통편**과 **권장 출발 시각**을 알려 주는 레트로 LCD 픽셀 동반자 앱입니다. 작은 픽셀 몬스터 *Mochi*가 남은 시간에 따라 표정과 행동을 바꿉니다.

*Métro Pocket est un compagnon pixel rétro (écran LCD vert) qui indique le dernier trajet pour rentrer chez soi et l'heure de départ conseillée. Les données réelles d'Île-de-France Mobilités ne sont pas encore connectées : l'application fonctionne avec des données fictives (DEMO).*

| macOS | Windows |
|---|---|
| <img src="apps/macos/snapshots/app-tour/04-home-fr-main.png" alt="macOS 홈 화면 (DEMO)" width="440"> | <img src="docs/review/windows/screenshots/home-fr-regular.png" alt="Windows 홈 화면 (DEMO)" width="440"> |

| iOS | Android | Linux |
|---|---|---|
| <img src="apps/ios/screenshots/uitest/01-home-fr.png" alt="iOS 홈 화면 (DEMO)" width="200"> | <img src="docs/evidence/android/home-fr.png" alt="Android 홈 화면 (DEMO)" width="200"> | <img src="docs/evidence/linux/mvp-regular-home-fr.png" alt="Linux 홈 화면 (DEMO)" width="330"> |

모든 화면은 각 앱을 실제로 실행해 찍었습니다. 환경은 macOS 앱, iPhone 17 Pro 시뮬레이터, Android 에뮬레이터(API 36), Docker 안의 Ubuntu 24.04, GitHub Actions의 Windows Server 2025 runner입니다. 데이터는 모두 가상(DEMO)입니다.

**포트폴리오 자료:**
- 시연 페이지: <https://jesuisj.github.io/metro-pocket/> (GitHub Pages). 원본은 [`docs/demo/index.html`](docs/demo/index.html)이고, 저장소를 받은 뒤 파일을 열면 오프라인으로도 볼 수 있습니다. 공개 사이트에는 이 페이지와 페이지가 쓰는 스크린샷·폰트만 올라갑니다(`scripts/build-pages.py`, `pages.yml`).
- 외부 소개 문서: [English](docs/portfolio/PROJECT_OVERVIEW.en.md) · [Français](docs/portfolio/PROJECT_OVERVIEW.fr.md)
- AI 활용 개발 사례: [docs/portfolio/AI_CASE_STUDY.md](docs/portfolio/AI_CASE_STUDY.md)

## 해결하려는 문제

- 밤늦게 파리에서 대중교통으로 집에 갈 수 있는지, 언제 나가야 하는지 알려면 여러 정보를 함께 봐야 합니다: 막차, 환승, 역까지 걷는 시간, 자정 이후 날짜 변경.
- 몇 분만 잘못 계산해도 마지막 교통편을 놓칩니다.
- Métro Pocket은 화면에서 **"출발까지 몇 분 남았나"** 하나를 가장 크게 보여 줍니다. 경로, 다음 열차, 탑승 가능 여부는 그 아래에 둡니다.
- 확인되지 않은 정보는 단정하지 않고 "미확인(UNKNOWN)"으로 표시합니다.

## 제작 목적

- **AI 활용 실험 프로젝트입니다.** Product Owner(사용자)는 코드를 직접 쓰지 않습니다.
  - 기획·디자인·개발·테스트·문서화·프로젝트 관리는 AI가 맡습니다.
  - 사용자는 제품 결정, 결과 검수, 권한 승인을 맡습니다.
- 목표는 AI에게 일을 맡기고, 결과를 검수하고, 반복해서 개선하는 방식을 익히는 것입니다.
- 아이디어는 스마트 교통 키링에서 출발했고, "막차", "실시간 교통", "귀가 도우미"를 합쳤습니다.

## 5개 네이티브 플랫폼

5개 OS를 각각 네이티브로 구현합니다. Flutter, Electron, 웹뷰처럼 여러 OS가 같은 UI 코드를 쓰는 방식은 사용하지 않습니다. 플랫폼끼리는 UI가 아니라 **데이터와 규칙**(`shared/`)만 공유합니다.

| OS | 언어 · UI | 실행 환경 | 사용자 검수 |
|---|---|---|---|
| macOS | Swift · SwiftUI | Mac에서 `.app` 실행 | 승인(2026-11-27) |
| iOS | Swift · SwiftUI (macOS와 같은 Swift 패키지) | iOS 시뮬레이터 | 승인(2026-12-05), 실제 iPhone 미검증 |
| Android | Kotlin · Jetpack Compose | 에뮬레이터(API 36) | 승인(2026-12-09), 실제 기기 미검증 |
| Linux | C11 · GTK 4 · CMake | Docker의 Ubuntu 24.04 + VNC | 승인(2026-12-10, 12/12), 실제 Linux PC 미검증 |
| Windows | C# · .NET 10 · WinUI 3 | GitHub Actions Windows runner | AI 기반 자동 검증으로 진행 승인(2026-12-12). 실제 PC 검수는 PC가 없어 보류(#26) |

## 주요 기능

아래 기능은 5개 앱 모두에서 **가상 데이터로** 구현하고, 자동 테스트와 실행으로 확인했습니다. 실제 교통 데이터로 검증한 기능은 없습니다.

| 기능 | 상태 |
|---|---|
| 3개 화면(홈, 경로 상세, 설정) | 구현 |
| 마지막 귀가 경로, 다음 교통편, 탑승 가능 여부(도보 + 여유 2분) | 구현(DEMO) |
| 권장 출발 시각(여유 5분), 남은 시간, 자정 이후 `+1` 표시, Europe/Paris 시간대와 서머타임 | 구현. 5개 앱이 같은 규칙과 같은 기준 결과로 테스트됨 |
| Mochi 6개 상태: `IDLE` `READY` `RUN` `DEADLINE_PASSED` `MISSED` `UNKNOWN` | 구현. 색만으로 구분하지 않음(문구와 그림 함께) |
| 프랑스어 / 영어 전환 | 구현 |
| 집 주소 기기 내 저장, 수동 출발역 | 구현. 재실행 후 복원 확인 |
| DEMO 시나리오 14개와 DEMO 시계(일시정지·되돌리기) | 구현. 모든 화면에 DEMO 표시, 숨기는 설정 없음 |
| Compact Mode(작은 창) | **macOS 전용.** 다른 플랫폼은 개발 예정 |
| 실제 교통 데이터(PRIM), 주소 검색, 위치(GPS) | **개발 예정.** 화면에 "연결되지 않음"으로 안내 |
| 대체 경로, 즐겨찾기, 알림 | 개발 예정 |

API를 쓸 수 없을 때 데모 데이터를 실제 정보처럼 보여 주지 않습니다. 확인되지 않은 막차 정보는 "미확인(UNKNOWN)"으로 표시합니다.

## 디자인

- **최종 디자인: Concept D — Retro Pocket**(2026-11-27 승인). 사양은 [docs/DESIGN.md](docs/DESIGN.md)에 있습니다.
  - 90년대 휴대용 게임기 감성, LCD 그린, 독자적인 픽셀 몬스터를 씁니다. 기존 캐릭터와 로고는 복제하지 않습니다.
- 색: Shell `#E5E3D7`, LCD `#B8C79B`, Secondary `#879E72`, Pixel secondary `#526B43`, Primary `#293C27` (`shared/design-tokens/tokens.json`)
- 프로토타입 [design/concept-d.html](design/concept-d.html)은 디자인 검증용입니다. 실제 앱은 네이티브로 구현했습니다.
- **플랫폼별 차이(사용자 시각 검수 후 결정 예정):** Linux·Windows의 DEMO 배지 색, 탭 위치, 초 단위 시계, 넓은 창 하단 띠가 Concept D와 다릅니다([docs/TASK011_QUALITY_AUDIT.md](docs/TASK011_QUALITY_AUDIT.md) Q-03~Q-05).

## 공통 데이터와 계산 규칙

플랫폼끼리는 UI 코드를 공유하지 않고 `shared/`의 데이터와 규칙만 공유합니다.

| 공유 자료 | 내용 |
|---|---|
| `shared/api-contracts/` | 경로·구간·데이터 상태 JSON 계약(`source`: `demo` 또는 `prim`, `fetchedAt`) |
| `shared/test-fixtures/` | DEMO 시나리오 10개와 기대 결과(기준 시점 29개): 자정 이후, 서머타임, 환승 불가, 경로 없음, 위치 거부, API 오류, 오래된 데이터 등 |
| `shared/translations/` | FR/EN 문구 118개 키 |
| `shared/design-tokens/` | Concept D 색과 간격 |
| `shared/expected/sweep.txt` | 독립 기준 구현이 만든 1,359줄 결과(4개 Core가 줄 단위로 일치해야 함) |

**계산 규칙(요약, 전체는 [docs/RULES_REFERENCE.md](docs/RULES_REFERENCE.md)):**
- 모든 시각은 Europe/Paris 기준입니다. 04:00 전 시각은 전날 운행일로 봅니다.
- 권장 출발 = 경로 출발 − 5분. 경로 출발에 첫 도보가 이미 들어 있으므로 도보를 다시 빼지 않습니다.
- Mochi:
  - 30분 초과 `IDLE`, 10~30분 `READY`, 10분 미만 `RUN`
  - 권장 시각이 지났지만 경로가 아직 출발 전이면 `DEADLINE_PASSED`
  - 막차로 확인된 경로가 출발했으면 `MISSED`
  - 데이터가 없거나 오류이면 `UNKNOWN`(시각을 보여 주지 않음)
- 다음 열차: (남은 분 − 역까지 도보)가 2분 이상이면 탑승 가능, 0~1분이면 빠듯함, 0분 미만이면 늦음.

## 플랫폼별 구조

5개 앱은 같은 계층을 따릅니다: **네이티브 UI → 도메인 로직 → `TransitDataProvider` → DEMO fixture(현재) 또는 PRIM(개발 예정)**.

| OS | 로직 | 화면 | 설정 저장 | 공통 자료 사용 방식 |
|---|---|---|---|---|
| macOS · iOS | `MetroPocketCore` (Swift Package) | `MetroPocketUI` (SwiftUI, 두 OS 공용) | UserDefaults | 앱 번들에 복사, 원본과 다르면 테스트 실패 |
| Android | `core` 모듈 (순수 Kotlin) | `app` 모듈 (Compose) | SharedPreferences | 빌드 때 `shared/`에서 생성 |
| Linux | `core` (C11 + GLib + json-glib) | GTK 4 | `~/.config/metro-pocket/settings.ini` (0600) | 빌드 때 `shared/`에서 복사 |
| Windows | `MetroPocket.Core` (C#) | WinUI 3 | `%LOCALAPPDATA%\MetroPocket\settings.json` | 빌드 때 `shared/`에서 연결 |

자세한 구조는 [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md), 실제 데이터 연동 설계는 [docs/REALTIME_DATA_DESIGN.md](docs/REALTIME_DATA_DESIGN.md)에 있습니다.

## 빌드 및 실행

### macOS

필요: macOS 14 이상, Xcode 26 또는 Command Line Tools(Swift 6). 인터넷 연결은 필요 없습니다.

```bash
sh scripts/build-macos-app.sh          # apps/macos/build/MetroPocket.app 생성 (ad-hoc 서명)
open apps/macos/build/MetroPocket.app
cd apps/macos && swift test            # 자동 테스트
```

- 단축키: ⌘1 홈, ⌘2 경로, ⌘3 또는 ⌘, 설정, ⇧⌘M Compact Mode, ⌘L FR/EN, ⌘S 설정 저장
- 메뉴 "Démo / Demo"에서 DEMO 시나리오, DEMO 시계 일시정지(⇧⌘P), 되돌리기(⇧⌘R)를 쓸 수 있습니다.
- 개발자 서명과 공증은 하지 않았습니다. 다른 Mac에서는 Gatekeeper 경고가 나올 수 있습니다.

### iOS (시뮬레이터)

필요: Xcode 26과 iOS 시뮬레이터. Apple Developer 계정은 필요 없습니다.

```bash
sh scripts/build-ios-sim.sh            # iPhone 17 Pro 시뮬레이터에 빌드·설치·실행
sh scripts/test-ios-ui.sh              # XCUITest 실행 + 스크린샷 내보내기
```

### Android (에뮬레이터)

필요: [docs/ANDROID_ENV.md](docs/ANDROID_ENV.md)의 명령줄 환경(JDK 17, Android SDK, AVD `metro_pocket_api36`). Android Studio는 필요 없습니다.

```bash
sh scripts/android-app.sh run          # 에뮬레이터 켜기 → 빌드 → 설치 → 실행
sh scripts/test-android.sh             # 전체 검증(에뮬레이터 필요)
sh scripts/ci-android.sh               # 에뮬레이터 없는 검증(CI와 같음, . scripts/android-env.sh 먼저)
```

- 인터넷 권한을 요청하지 않습니다.
- Mac 키보드로 입력할 때는 macOS 입력 소스를 **ABC(영문)** 로 바꿔 주세요.

### Linux (Docker + VNC)

필요: Docker. 사용 방법은 [docs/LINUX_ENV.md](docs/LINUX_ENV.md), 앱 설명은 [docs/LINUX_MVP.md](docs/LINUX_MVP.md)에 있습니다.

```bash
sh scripts/test-linux-app.sh           # 빌드, ctest, ASan·UBSan·Valgrind, 실제 GTK 4 앱 검사
```

### Windows

Mac에는 설치할 것이 없습니다. GitHub Actions(`windows.yml`)가 빌드, ZIP 생성, 실제 앱 GUI 자동 검사를 합니다.

- 실행 파일: Actions run의 Artifact `MetroPocket-win-x64` ZIP을 새 폴더에 풀고 `MetroPocket.exe`를 실행합니다(x64, .NET 설치 불필요, **코드 서명 없음**).
- 검수 안내: [docs/WINDOWS_REVIEW.md](docs/WINDOWS_REVIEW.md), 기능과 결과: [docs/WINDOWS_MVP.md](docs/WINDOWS_MVP.md), 자동 검증 근거: [docs/WINDOWS_VERIFICATION.md](docs/WINDOWS_VERIFICATION.md)

## 테스트와 CI

**공통 규칙 검증:**
- 시간 계산 규칙은 [docs/RULES_REFERENCE.md](docs/RULES_REFERENCE.md)에 있습니다.
- 앱 코드와 독립된 Python 기준 구현([`scripts/reference-sweep.py`](scripts/reference-sweep.py))이 9개 시나리오를 1분 간격으로 계산합니다. 결과는 1,359줄이고 [`shared/expected/sweep.txt`](shared/expected/sweep.txt)에 있습니다.
- 4개 Core(Swift·Kotlin·C·C#)가 이 결과와 한 줄씩 같아야 합니다. 이와 별도로 공통 fixture 10개의 기준 시점 29개도 모두 검사합니다.

| 플랫폼 | 자동 검사 | 최근 결과 |
|---|---|---|
| 공통 리소스 | 기준 sweep(3개 시간대), FR/EN 키 118개, 색 토큰, fixture 목록 | CI 통과 |
| macOS | `swift test` 79개(sweep, Mochi 그림, 화면 스냅샷 포함) + `.app` 빌드 | 로컬·CI 통과 |
| iOS | XCUITest 7개(실제 탭·입력, 접근성 이름 포함) | 로컬·CI 7/7 통과 |
| Android | core 66개, 빌드·APK 검사. CI 에뮬레이터에서 UI 테스트 9개 + 실행 검사 39개(TASK 015-C). 로컬 실행 검사는 PO 앱 설정 복원 1항목을 더해 40개 | CI 9/9·39/39(연속 3회), 로컬 40/40 |
| Linux | ctest 56개 × 3개 시간대, ASan·UBSan·Valgrind, sweep 음성 검사, 실제 GTK 4 앱 검사 109개(로컬, 접근성 이름·가짜 키 누출 검사 포함) | 로컬 109/109 (3회 연속), CI 통과 |
| Windows | 공통 로직 78개(Windows + Ubuntu 3개 시간대), 실제 앱 GUI 검사 215개 × 3회 연속 | CI 통과 |

- **품질 게이트 `ci.yml` (TASK 015-E):** 모든 PR과 main push에서 실행됩니다. main은 PR 필수이고, 필수 검사는 `quality gate` 하나입니다.
  - `scripts/ci-changes.py`가 바뀐 파일로 필요한 영역(`shared`, `apple`, `android`, `linux`, `windows`, `demo`)을 고르고, 비밀정보 검사(`secrets`)는 항상 실행합니다.
  - 수동 실행(workflow_dispatch)은 5개 플랫폼 전체를 검사하고 플랫폼별 시험용 빌드 결과물(SHA-256 포함 `ARTIFACT-INFO.txt`)을 만듭니다(TASK 015-F).
  - 그 밖의 workflow: `pages`(시연 페이지 배포), `android-deps`(Gradle 의존성 그래프 제출), 브랜치 push용 `secrets`.
  - 공개 저장소의 무료 표준 runner를 씁니다. 비밀정보는 쓰지 않고, Action은 commit SHA로 고정합니다.
- **Mac 없이 휴대폰으로 개발하는 방법:** [docs/CI_CD.md](docs/CI_CD.md) (TASK 015-G에서 클라우드 세션 → PR → 실패 → 수정 → 휴대폰 병합까지 실제로 검증)
- 상세 결과와 run 링크는 [docs/TEST_REPORT.md](docs/TEST_REPORT.md)에 있습니다. 실행하지 않은 테스트는 성공으로 기록하지 않습니다.
- **아직 검증하지 않은 것:**
  - 실제 기기(iPhone, Android 폰, Linux PC, Windows PC)
  - 화면 낭독기(VoiceOver·TalkBack·Orca·Narrator)
  - 고해상도(HiDPI)·터치·장시간 실행
  - 실제 교통 데이터

## AI 활용 개발 방식

| 역할 | 담당 |
|---|---|
| Product Owner (사용자) | 제품 결정, 화면 검수, 업무 지시, 권한 승인 |
| ChatGPT | 기획, 프롬프트 설계, 결과 분석 |
| Claude Code | 파일 생성·수정, 빌드, 테스트, CI, Git, 문서 관리 |

- 작업 순서: 계획 → 작은 단위 구현 → 실제 테스트 → 실패 분석과 수정 → 결과 보고 → 사용자 검수
- 모든 push 전에 `scripts/secret-scan.sh`로 비밀정보를 검사합니다(전체 Git 이력, 이미지 안 텍스트, 작성자 이메일 포함). 같은 검사와 자체 검사(`scripts/secret-scan-selftest.sh`, 실행할 때 만든 가짜 키 사용)가 모든 push에서 CI(`secrets.yml`)로도 돕니다.
- 작업 기록: [docs/AI_WORKFLOW.md](docs/AI_WORKFLOW.md), 일정: [docs/ROADMAP.md](docs/ROADMAP.md), 구조: [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md)
- Project 보드: [Métro Pocket Development](https://github.com/users/JesuisJ/projects/1)

## 프로젝트 구조

```
metro-pocket/
├── apps/
│   ├── macos/      # Swift Package: MetroPocketCore(로직), MetroPocketUI(SwiftUI 화면), macOS 앱, 테스트
│   ├── ios/        # Xcode 프로젝트(iPhone 앱 + XCUITest). 위 Swift Package를 그대로 사용
│   ├── android/    # Gradle: core(Kotlin 로직, JVM 테스트) + app(Compose 앱, UI 테스트)
│   ├── linux/      # C11 + GTK 4 + CMake: core(로직, GLib 테스트) + app
│   └── windows/    # C# .NET 10: MetroPocket.Core + 테스트 + WinUI 3 앱 + GUI 검사(tools/ui-probe.ps1)
├── shared/         # 5개 플랫폼 공통 데이터(UI 코드는 공유하지 않음)
│   ├── api-contracts/   test-fixtures/   translations/   design-tokens/
│   └── expected/        # 독립 기준 sweep 결과
├── scripts/        # 빌드·테스트·CI 스크립트, secret-scan.sh, reference-sweep.py, check-shared-resources.py
├── design/         # 디자인 시안 HTML 프로토타입과 검수 문서
├── docs/           # 기획·설계·검증 문서
└── .github/workflows/  # shared, apple, android, linux, windows, secrets
```

## 개인정보 보호와 보안

- 현재 앱은 회원가입, 사용 기록 수집, 네트워크 요청이 없습니다. Android 앱은 인터넷 권한을 요청하지 않습니다.
- 집 주소와 출발역은 기기에만 저장합니다. 로그에는 장소를 남기지 않습니다(Linux·Windows는 자동 검사).
- 스크린샷과 테스트에는 가상 주소만 씁니다.
- push 전 비밀정보 검사와 CI 검사(`secrets.yml`)는 위 "AI 활용 개발 방식"에 적었습니다.
- 실제 API 키 처리(개발 예정): 사용자가 본인 키를 넣고, OS의 자격 증명 저장소에 보관하며, 화면에는 마지막 4자만 보여 줍니다. 로그와 스크린샷에는 남기지 않습니다.

## 한계와 범위 밖

- **실제 교통 데이터를 연결하지 않았습니다.** PRIM API 키 발급이 보류 중이고, 실제 API 요청은 한 번도 하지 않았습니다.
- 주소 검색과 위치(GPS)는 없습니다. 주소는 직접 입력해 기기에만 저장합니다.
- **실제 기기 검수:** macOS만 실제 Mac에서 했습니다. iOS·Android·Linux·Windows는 시뮬레이터·에뮬레이터·Docker·CI runner에서만 확인했습니다.
- **배포:** 코드 서명, 공증, 스토어 배포, Linux 패키지는 하지 않았습니다.
- Compact Mode는 macOS에만 있습니다.

## 향후 개발 계획

1. PRIM 키 발급(사용자 작업, #21)과 이용 약관 확인
2. 첫 실제 요청 검증(최대 20회, 별도 승인 후)과 공통 계약 변환 (TASK 012-C)
3. 5개 플랫폼 PRIM 공급자 구현: 오류, 캐시, 오래된 데이터 표시 (TASK 012-D)
4. 데이터 출처 표기 문구 확정(#23)
5. 실제 기기·화면 낭독기 검수(Windows PC 먼저, #26), 사용자 시각 검수 후 Linux·Windows 디자인 차이 정리
6. 코드 서명과 배포는 별도 결정. 하드웨어 키링은 후속 아이디어로만 남겨 둡니다.

## 교통 데이터 출처

- 사용할 데이터: [Île-de-France Mobilités PRIM](https://prim.iledefrance-mobilites.fr/)(Navitia journeys / places / departures, Prochains Passages). 조사 결과는 [docs/API_RESEARCH.md](docs/API_RESEARCH.md)에 있습니다.
- **실제 API 요청은 아직 하지 않았습니다.** 그동안 가상 데이터(DEMO)로 개발하고, 화면에 항상 DEMO로 표시합니다.
- 교통 데이터 © Île-de-France Mobilités. IDFM 자체 라이선스(Licence Mobilités / API별 이용 약관)를 따릅니다. 정확한 출처 표기 문구는 아직 확인 중입니다.

환경 변수(실제 API, 개발 예정): `cp .env.example .env` 후 `PRIM_API_KEY=`에 본인 키를 넣습니다. `.env`는 Git에서 제외됩니다. API 키, 집 주소, 위치 정보는 절대 commit하지 마세요.

## 라이선스

- 코드와 문서: [MIT](LICENSE). MIT 라이선스는 외부 교통 데이터에는 **적용되지 않습니다.**
- 픽셀 폰트 Pixelify Sans, Press Start 2P는 각 저작자의 SIL Open Font License 1.1을 따릅니다.
  - 라이선스 파일은 [design/assets/fonts/](design/assets/fonts/)에 있습니다.
  - 각 앱 번들(macOS `Contents/Resources/Licenses`, Android APK, Linux·Windows 빌드)에도 함께 들어갑니다.
