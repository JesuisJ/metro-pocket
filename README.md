# Métro Pocket

> 🚧 **개발 초기 단계입니다.** macOS 앱은 **DEMO 데이터로 실행되며 사용자 검수를 거쳐 승인되었습니다**(2026-11-27). iOS 앱은 시뮬레이터에서 DEMO 데이터로 실행되며 사용자 검수를 거쳐 승인되었습니다(2026-12-05, 실제 iPhone 미검증). Android 앱은 에뮬레이터에서 DEMO 데이터로 실행되며 사용자 검수를 거쳐 승인되었습니다(2026-12-09, 실제 Android 기기 미검증). 실제 교통 API는 아직 연결하지 않았습니다. Linux 앱(C11 + GTK 4)은 Docker의 Ubuntu 24.04에서 DEMO 데이터로 실행되며 사용자 검수 12/12를 거쳐 승인되었습니다(2026-12-10, 실제 Linux PC 미검증). Windows 앱(C# + WinUI 3)은 DEMO 데이터로 3개 화면을 구현했고, GitHub Actions의 Windows runner에서 실제 앱 GUI 자동 검사 200개를 3회 연속 통과했습니다(2026-12-11). PO 결정에 따라 AI 기반 자동 검증으로 진행 승인되었습니다(2026-12-12, [docs/WINDOWS_VERIFICATION.md](docs/WINDOWS_VERIFICATION.md)). 사용자 시각 검수는 나중에 진행합니다. 실제 Windows PC는 미검증입니다([docs/WINDOWS_MVP.md](docs/WINDOWS_MVP.md), 검수 안내 [docs/WINDOWS_REVIEW.md](docs/WINDOWS_REVIEW.md)). Linux 개발 환경(Docker + Ubuntu 24.04 + GTK4, VNC로 화면 확인)은 승인되었습니다(2026-12-10).

## 프로젝트 소개

Métro Pocket은 파리와 일드프랑스(Île-de-France)의 실제 교통 데이터를 이용해 **집에 갈 수 있는 마지막 교통편**과 **권장 출발 시각**을 알려주는 레트로 LCD 픽셀 동반자 앱입니다. 작은 픽셀 몬스터(가칭 *Mochi*)가 남은 시간에 따라 표정과 행동을 바꿉니다.

*Métro Pocket est un compagnon pixel rétro (écran LCD vert) qui indique le dernier trajet pour rentrer chez soi et l'heure de départ conseillée, à partir des données réelles d'Île-de-France Mobilités.*

## 제작 목적 및 배경

- **AI 활용 실험 프로젝트입니다.** Product Owner(사용자)는 코드를 직접 작성하지 않습니다. 기획, 디자인, 개발, 테스트, 문서화, 프로젝트 관리를 모두 AI에게 맡기고, 사용자는 제품 결정, 결과 검수, 권한 승인만 담당합니다.
- 주된 목표는 AI에게 업무를 맡기고, 결과를 검수하고, 반복해서 개선하는 능력을 기르는 것입니다.
- 아이디어는 스마트 교통 키링 레퍼런스에서 출발했습니다. 여기에 "막차", "실시간 교통", "귀가 도우미"를 합쳤습니다.

## 주요 기능

아래 "macOS·iOS·Android (DEMO)"는 각 앱에서 **가상 데이터로** 구현하고 자동 테스트와 실행으로 확인한 상태입니다. 실제 교통 데이터로 검증한 기능은 아직 없습니다.

| 기능 | 우선순위 | 상태 |
|---|---|---|
| 집 주소 기기 내 저장, 수동 출발역 | P0 | macOS·iOS·Android (DEMO): 저장과 재실행 후 복원 확인. **주소 검색과 위치 사용은 개발 예정**(화면에 "Recherche indisponible / Search unavailable" 버튼과 "연결되지 않음" 안내 표시, 주소는 직접 입력 후 저장) |
| 마지막 귀가 가능 경로, 다음 교통편 | P0 | macOS·iOS·Android (DEMO): 가상 시나리오 표시. **실제 경로 탐색은 개발 예정** |
| 권장 출발 시각(여유 5분), 남은 시간, 탑승 가능 여부(여유 2분), 몬스터 6개 상태 | P0 | macOS·iOS (DEMO): 같은 로직(`MetroPocketCore`), Android: 같은 규칙을 Kotlin으로 옮김(같은 fixture로 테스트), 경계값 테스트 |
| 실제 데이터 연결 | P0 | 개발 예정 (PRIM 보류) |
| 명시적인 DEMO 모드 | P0 | macOS·iOS·Android: 모든 화면에 DEMO 표시 (숨기는 설정 없음) |
| 3개 화면: 메인, 경로 상세, 설정 | P0 | macOS·iOS·Android: 구현. 첫 실행 안내(온보딩) 흐름은 개발 예정 |
| 프랑스어 / 영어 전환 | P0 | macOS·iOS·Android: 구현 |
| 캐릭터 반복 애니메이션 | P1 | macOS·iOS·Android: 2프레임 애니메이션 구현 ("동작 줄이기" 설정 존중) |
| 대체 경로 | P1 | 개발 예정 |
| 즐겨찾기, 알림, 커스터마이징 | P2 | 개발 예정 |

API를 쓸 수 없을 때는 데모 데이터를 실제 정보처럼 보여주지 않습니다. 확인되지 않은 막차 정보는 "추정 / 미확인"으로 표시합니다.

## 디자인 콘셉트

- 1990년대 초기 다마고치 감성, LCD 그린, 독자적인 단순 픽셀 몬스터. 기존 캐릭터와 로고는 복제하지 않습니다.
- 임시 색상: Shell `#E5E3D7`, LCD `#B8C79B`, Secondary `#879E72`, Pixel secondary `#526B43`, Primary `#293C27`
- 몬스터 상태: `IDLE`, `READY`, `RUN`, `DEADLINE_PASSED`, `MISSED`, `UNKNOWN`. 상태를 색상만으로 구분하지 않습니다.
- **최종 디자인: Concept D — Retro Pocket** (A·B·C 통합안). 최종 승인 상태: **Approved (2026-11-27)**. 사양: [docs/DESIGN.md](docs/DESIGN.md)
  - 크림색 기기 안의 녹색 LCD에 Mochi, 말풍선, 픽셀 카운트다운을 두고, 아래 카드에 마지막 귀가 경로와 다음 교통편을 보여줍니다.
  - 모바일(하단 탭), 데스크톱(상단 탭, 2단), Compact Mode(미니 창), 128×64 하드웨어 참고안을 디자인했습니다.
  - 프로토타입: [design/concept-d.html](design/concept-d.html), 비교: [design/index.html](design/index.html), 검수: [design/DESIGN_REVIEW.md](design/DESIGN_REVIEW.md)
  - 이전 시안 A(Physical Tamagotchi), B(Full LCD), C(Modern Retro)는 비교용으로 보존합니다.
  - HTML 프로토타입은 디자인 검증용이며, 실제 앱은 네이티브로 구현합니다.

자세한 내용: [docs/DESIGN.md](docs/DESIGN.md)

## 지원 플랫폼 및 기술 스택

5개 OS를 각각 네이티브로 구현합니다. Flutter, Electron, 웹뷰처럼 여러 OS가 같은 UI 코드를 쓰는 방식은 사용하지 않습니다.

| OS | 언어 | UI |
|---|---|---|
| macOS | Swift | SwiftUI |
| iOS | Swift | SwiftUI |
| Android | Kotlin | Jetpack Compose |
| Linux | C | GTK 4 / CMake |
| Windows | C# | WinUI 3 |

## 프로젝트 디렉터리 구조

```
metro-pocket/
├── apps/
│   ├── macos/                # Swift Package: MetroPocketCore(로직), MetroPocketUI(SwiftUI 공통 화면), macOS 앱, 테스트
│   ├── ios/                  # Xcode 프로젝트(iPhone 앱 + XCUITest). 위 Swift Package를 그대로 참조
│   ├── android/              # Gradle 프로젝트: core(Kotlin 로직, JVM 테스트) + app(Jetpack Compose 앱, UI 테스트)
│   ├── linux/                # C11 + GTK 4 + CMake: core(로직, GLib 테스트) + app(GTK 4 화면)
│   └── windows/              # C# .NET 10: MetroPocket.Core(로직) + 테스트 + WinUI 3 DEMO MVP 앱 + GUI 검사(tools/ui-probe.ps1)
├── shared/                   # 5개 플랫폼 공통 명세 (작성됨, UI 코드는 공유하지 않음)
│   ├── api-contracts/        # 데이터 계약 JSON Schema
│   ├── test-fixtures/        # DEMO 시나리오 10종 + 기대 결과
│   ├── translations/         # FR/EN 문구 원본
│   └── design-tokens/        # 색상, 간격, 규칙 값
├── scripts/                  # secret-scan.sh, build-macos-app.sh, build-ios-sim.sh, test-ios-ui.sh, android-app.sh, test-android.sh, sync-shared.sh
├── design/                   # 디자인 시안 HTML 프로토타입, 스크린샷, 검수 문서 (작성됨)
├── docs/                     # 기획 및 기록 문서 (작성됨)
│   ├── PRD.md  DESIGN.md  ARCHITECTURE.md  ROADMAP.md
│   ├── AI_WORKFLOW.md  TEST_REPORT.md  API_RESEARCH.md
├── CLAUDE.md                 # Claude Code 작업 지침
├── .env.example              # 환경 변수 예시 (키 값 없음)
└── LICENSE
```


## 개발 진행 상황

| OS | 구현 | 빌드 | 실행 | 실제 API |
|---|---|---|---|---|
| macOS | 구현 (DEMO) | 빌드 검증 | 실행 검증, **사용자 검수 승인** (2026-11-27) | 미검증 |
| iOS | 구현 (DEMO) | 시뮬레이터용 빌드 검증 | iOS 시뮬레이터 실행 + XCUITest 검증, 사용자 승인. 실제 iPhone 미검증 | 미검증 |
| Android | 구현 (DEMO) | 디버그 APK 빌드 검증 | 에뮬레이터(API 36) 실행 + UI 테스트 검증, **사용자 검수 승인** (2026-12-09). 실제 Android 기기 미검증 | 미검증 |
| Linux | 구현 (DEMO) | Docker(Ubuntu 24.04)에서 빌드 검증 | 가상 디스플레이 + VNC(5902) 실행 검증 (자동 94개), **사용자 검수 승인** (2026-12-10). 실제 Linux PC 미검증 | 미검증 |
| Windows | 구현 (DEMO) | GitHub Actions에서 x64 빌드·ZIP 검증 | CI runner에서 실제 앱 GUI 검사 204개 × 3회 연속 통과, **AI 기반 자동 검증 승인** (2026-12-12). 실제 Windows PC·사용자 시각 검수 미실행 | 미검증 |

완료한 준비 작업:
- 기획 문서
- 개발 환경 조사
- Swift Command Line Tools로 SwiftUI 빌드 가능 여부 시험 (앱 코드 아님)
- GitHub 저장소 공개, Issues 및 라벨 구성
- Xcode 26.2 연결, iOS 26.3.1 시뮬레이터 런타임 설치 및 홈 화면 부팅 확인
- GitHub Project 보드: [Métro Pocket Development](https://github.com/users/JesuisJ/projects/1)
- 디자인 시안 A·B·C와 최종안 D HTML 프로토타입 (자동 테스트 343개 통과, 네트워크 차단 상태에서 실행, **Approved**)
- push 전 비밀정보 자동 검사 스크립트 (`scripts/secret-scan.sh`)
- macOS 네이티브 MVP (TASK 006): Swift 자동 테스트 76개 통과, `.app` 실행과 창 캡처 확인 — [docs/TASK006_MACOS_MVP_PLAN.md](docs/TASK006_MACOS_MVP_PLAN.md)
- macOS MVP 사용자 검수 8개 항목 통과, 승인 (TASK 007)
- iOS 네이티브 앱 (TASK 007): 시뮬레이터 실행, XCUITest 4개 통과, macOS와 같은 로직 사용
- Android 명령줄 개발 환경 (TASK 008-B): JDK 17, Android SDK, 에뮬레이터 API 36, 검증용 Compose 앱 실행 확인 — [docs/ANDROID_ENV.md](docs/ANDROID_ENV.md)
- Linux 개발 환경 (TASK 009-B): Docker + Ubuntu 24.04 + GTK 4.14 + VNC(5902), GitHub Actions. 조건부 승인(2026-12-10). 사용 방법: [docs/LINUX_ENV.md](docs/LINUX_ENV.md)
- Linux 네이티브 앱 (TASK 009-C): C11 + GTK 4 + json-glib, 3개 화면, Mochi 6상태, DEMO 시나리오 14개, FR/EN, 설정 저장. 공통 fixture 전체 검증, ASan·UBSan·LeakSanitizer·Valgrind 통과, 자동 검증 94개 통과. **사용자 검수 12/12 통과, 최종 승인 (2026-12-10)**. 미구현: PRIM·GPS·실제 주소 검색·Compact Mode·Linux 패키징 — [docs/LINUX_MVP.md](docs/LINUX_MVP.md)
- Windows 개발 환경 조사와 MVP 계획 (TASK 010-A) — [docs/TASK010_WINDOWS_PLAN.md](docs/TASK010_WINDOWS_PLAN.md)
- Windows 개발 환경 검증과 C# 공통 로직 (TASK 010-B): GitHub Actions에서 WinUI 3 빌드·실행·GUI 자동화·스크린샷 — [docs/WINDOWS_ENV.md](docs/WINDOWS_ENV.md)
- Windows 네이티브 MVP (TASK 010-C): C# + WinUI 3, 3개 화면, Mochi 6상태, DEMO 시나리오 14개, FR/EN, 설정 저장, 3단계 창 레이아웃, 앱 아이콘. GUI 자동 검사 200개 × 3회 연속 통과. **사용자 검수 전**. 미구현: PRIM·GPS·실제 주소 검색·Compact Mode·코드 서명 — [docs/WINDOWS_MVP.md](docs/WINDOWS_MVP.md)
- Windows 사용자 검수 자료 (TASK 010-D): 실제 Windows 스크린샷과 Concept D 비교 검수 페이지 `docs/review/windows/index.html`, ZIP 다운로드·SHA-256·재생성 안내 — [docs/WINDOWS_REVIEW.md](docs/WINDOWS_REVIEW.md)
- Android 네이티브 앱 (TASK 008-C): Kotlin + Jetpack Compose, 핵심 로직 테스트 65개와 에뮬레이터 UI 테스트 8개 통과, 실제 실행 검증 39개 항목 통과, 화면 키보드(프랑스어 악센트) 입력 확인, 사용자 검수 승인 (TASK 008-C~E, 2026-12-09)
- 교통 API 문서 조사 (실제 요청은 아직 안 함)

자세한 일정과 검증 증거: [docs/ROADMAP.md](docs/ROADMAP.md), [docs/TEST_REPORT.md](docs/TEST_REPORT.md)

## 설치 및 실행 방법

### macOS (DEMO 데이터)

필요: macOS 14 이상, Xcode 26 또는 Command Line Tools (Swift 6). 인터넷 연결은 필요 없습니다.

```bash
sh scripts/build-macos-app.sh          # apps/macos/build/MetroPocket.app 생성 (ad-hoc 서명)
open apps/macos/build/MetroPocket.app  # 또는 Finder에서 더블클릭
```

- 테스트: `cd apps/macos && swift test`
- 검수용 화면 이미지: `cd apps/macos && swift run MetroPocketSnapshots <폴더>`
- 단축키: ⌘1 홈, ⌘2 경로, ⌘3 또는 ⌘, 설정, ⇧⌘M Compact Mode 전환, ⌘L FR/EN 전환, ⌘S 설정 저장
- 메뉴 "Démo / Demo": DEMO 시나리오(Mochi 6개 상태, 자정 이후, 서머타임, 환승 불가, 오류 등) 선택, DEMO 시계 일시정지(⇧⌘P), 시나리오 시각으로 되돌리기(⇧⌘R)
- DEMO 시계는 시나리오 시각(기본 23:49)에서 실제 시간과 함께 흐릅니다. 기다리면 READY → RUN처럼 상태가 바뀝니다.
- 개발자 서명과 공증은 하지 않았습니다. 다른 Mac으로 옮기면 Gatekeeper 경고가 나올 수 있습니다.

### iOS (시뮬레이터, DEMO 데이터)

필요: Xcode 26 (iOS 26.2 SDK), 설치된 iOS 시뮬레이터. Apple Developer 계정은 필요 없습니다(시뮬레이터 전용).

```bash
sh scripts/build-ios-sim.sh                  # iPhone 17 Pro 시뮬레이터에서 빌드, 설치, 실행
sh scripts/build-ios-sim.sh "iPhone 16e"     # 다른 시뮬레이터
sh scripts/test-ios-ui.sh                    # XCUITest 실행 + 스크린샷 내보내기
```

- Xcode에서 `apps/ios/MetroPocketiOS.xcodeproj`를 열고 ▶︎ 실행해도 됩니다.
- 하단 탭으로 화면을 이동합니다. 설정 화면 아래의 "Outils de démo / Demo tools"에서 DEMO 시나리오 10종과 시계 일시정지를 쓸 수 있습니다.
- 실제 iPhone 설치와 App Store 배포는 범위 밖입니다.

### Android (에뮬레이터, DEMO 데이터)

필요: [docs/ANDROID_ENV.md](docs/ANDROID_ENV.md)의 명령줄 개발 환경(JDK 17, Android SDK, AVD `metro_pocket_api36`). Android Studio는 필요 없습니다. 빌드 결과물은 iCloud 밖(`~/Library/Caches/metro-pocket/android`)에 만들어집니다.

```bash
sh scripts/android-app.sh run          # 이것 하나로 충분: 에뮬레이터가 꺼져 있으면 켜고(1–2분), APK가 없으면 빌드, 설치(저장된 설정 유지) 후 실행
sh scripts/android-app.sh run MISSED   # DEMO 시나리오를 지정해 실행
sh scripts/android-app.sh build        # 핵심 로직 테스트 + 디버그 APK 빌드
sh scripts/test-android.sh             # 전체 검증(에뮬레이터 필요). 앱에 저장된 설정은 백업 후 원래대로 복원
```

- 하단 탭(Accueil / Trajet / Réglages)으로 화면을 이동합니다. 설정 화면 아래의 "Outils de démo / Demo tools"에서 DEMO 시나리오와 시계 일시정지를 쓸 수 있습니다.
- 인터넷 권한을 요청하지 않습니다. 주소는 이 기기에만 저장됩니다.
- 마지막 줄에 `OK: Métro Pocket is running`이 나오면 성공입니다. 실패하면 `ERROR:`로 시작하는 이유가 나오고 종료 코드가 0이 아닙니다.
- 입력: 입력칸을 클릭하면 에뮬레이터 화면 키보드(프랑스어 AZERTY, 🌐 키로 영어 전환)가 나타납니다. 마우스로 키를 클릭해 입력하고, e를 길게 누르면 é è ê ë를 고를 수 있습니다. Mac 키보드로 입력할 때는 macOS 입력 소스를 **ABC(영문)** 로 바꿔 주세요(한글 입력 상태에서는 입력이 전달되지 않을 수 있음). `run`이 이 키보드 설정을 자동으로 맞춥니다.
- 키보드 닫기: 화면 키보드의 ✓ 또는 ◀(뒤로) 버튼. 뒤로 가기: 에뮬레이터 하단의 ◀ 버튼.
- 실제 Android 기기 설치와 Google Play 배포는 범위 밖입니다.

### Windows (DEMO MVP, 사용자 검수 전)

GitHub Actions(`.github/workflows/windows.yml`)가 Windows runner에서 공통 로직 테스트, WinUI 3 빌드, ZIP 생성, 실제 앱 GUI 자동 검사(3회 연속)를 수행합니다. Mac에는 설치할 것이 없습니다.

- 실행 파일: Actions run 페이지의 Artifact `MetroPocket-win-x64`에 있는 ZIP을 새 폴더에 풀고 `MetroPocket.exe`를 실행합니다(x64, .NET 설치 불필요, 코드 서명 없음). 실제 Windows PC에서는 아직 검증하지 않았습니다.
- 옵션: `MetroPocket.exe --help` (예: `--scenario=RUN --lang=en --screen=route`)
- 사용자 검수: Mac에서 `open docs/review/windows/index.html`로 검수 페이지(실제 Windows 스크린샷, Concept D 비교, 체크리스트)를 엽니다. 다운로드·SHA-256·만료 후 재생성 방법은 [docs/WINDOWS_REVIEW.md](docs/WINDOWS_REVIEW.md)에 있습니다.
- 기능, 검증 결과, 스크린샷 위치, 받는 방법: [docs/WINDOWS_MVP.md](docs/WINDOWS_MVP.md). 환경 검증: [docs/WINDOWS_ENV.md](docs/WINDOWS_ENV.md)

### 환경 변수 (실제 API, 개발 예정)

```bash
cp .env.example .env
# .env 파일의 PRIM_API_KEY= 뒤에 본인의 PRIM API 키를 입력합니다.
```

`.env`는 Git에서 제외됩니다. API 키, 집 주소, 위치 정보는 절대 commit하지 마세요.

## AI 활용 개발 방식

| 역할 | 담당 |
|---|---|
| Product Owner (사용자) | 제품 결정, 화면 검수, 업무 지시, 권한 승인 |
| ChatGPT | 기획, 프롬프트 설계, 결과 분석 |
| Claude Code | 파일 생성·수정, 빌드, 테스트, Git, 문서 관리 |

작업 순서: 계획 → 작은 단위 구현 → 실제 테스트 → 실패 분석 및 수정 → 결과 보고 → 사용자 검수.
실행하지 않은 테스트는 성공으로 기록하지 않습니다. 모든 작업 기록은 [docs/AI_WORKFLOW.md](docs/AI_WORKFLOW.md)에 남깁니다.

## 교통 데이터 출처

사용할 데이터: [Île-de-France Mobilités PRIM](https://prim.iledefrance-mobilites.fr/) (Navitia journeys / places / departures, Prochains Passages). 조사 결과는 [docs/API_RESEARCH.md](docs/API_RESEARCH.md)에 있습니다. **실제 API 요청은 아직 하지 않았습니다.** PRIM 사이트 접속 문제로 API 키 발급이 보류되어 있습니다. 그동안 가상 데이터(DEMO)로 개발하며, 화면에 항상 DEMO로 표시합니다.

교통 데이터 © Île-de-France Mobilités. 이 데이터는 IDFM 자체 라이선스(Licence Mobilités / API별 이용 약관)를 따릅니다. 정확한 출처 표기 문구는 아직 확인 중입니다.

## 라이선스

코드와 문서: [MIT](LICENSE). MIT 라이선스는 외부 교통 데이터에는 **적용되지 않습니다.**

픽셀 폰트 Pixelify Sans, Press Start 2P는 각 저작자의 SIL Open Font License 1.1을 따릅니다. 라이선스 파일은 [design/assets/fonts/](design/assets/fonts/)에 함께 들어 있고, macOS 앱 번들(`Contents/Resources/Licenses`)에도 포함됩니다.
