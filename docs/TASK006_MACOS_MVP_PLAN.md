# TASK 006 — macOS 네이티브 MVP 구현 계획

작성: 2026-11-27 (TASK 005-B). **구현 완료 (TASK 006, 2026-11-27). 결과는 문서 끝 "9. 구현 결과"를 본다. PO 검수 대기.**
기준 디자인: `docs/DESIGN.md`의 "최종 디자인 사양 — Concept D (Approved)".
관련 Issue: #13 (macOS 네이티브 MVP), #11 (데이터 계약과 fixture), #12 (막차 계산 로직).

## 1. 목표와 범위
- Swift와 SwiftUI로 만든 **macOS 네이티브 앱**. HTML, WebView, 크로스 플랫폼 프레임워크는 쓰지 않는다.
- 데이터는 **Mock만** 쓴다(`MockTransitDataProvider`). PRIM은 보류하며, 실제 API 연동은 미완료로 기록한다.
- 범위:
  - 홈, 경로 상세, 설정 화면
  - FR/EN 전환, Mochi 6개 상태
  - 창 크기에 반응하는 배치(1단 / 2단 / 3단)
  - Compact Mode 창(디자인 사양 수준. "항상 위" 기능은 선택 과제)
  - 설정 저장(재실행 후 유지)
  - 항상 보이는 DEMO 표시
- 범위 밖: iOS·Android·Linux·Windows 구현, 실제 위치 권한 요청, 주소 검색 API, 알림, 앱스토어 배포, 코드 서명과 공증.

## 2. 확인된 환경 (2026-11-26~27)
- Intel MacBook Pro 2020, macOS 26.2, Xcode 26.2 (`xcode-select` → `/Applications/Xcode.app`), Swift 6.2.3, macOS SDK 26.2.
- Command Line Tools만으로도 SwiftUI 실행 파일 빌드와 Swift Testing 실행을 검증했다(TASK 002). 지금은 Xcode가 연결되어 있다.
- 추가 도구 설치는 하지 않는다. XcodeGen이나 Tuist 같은 프로젝트 생성기는 쓰지 않는다.

## 3. 프로젝트 구성 방식 (제안)
**Swift Package Manager 기반**으로 구성한다.
- `apps/macos/Package.swift` 하나로 라이브러리 2개, 앱 실행 파일 1개, 테스트를 관리한다. Xcode로 열어 편집하고 실행할 수 있다.
- `.app` 번들은 `scripts/build-macos-app.sh`로 만든다. 단계: `swift build -c release` → `Contents/MacOS`, `Info.plist`, `Resources`(폰트, 번역) 구성 → ad-hoc 서명(`codesign -s -`).
- 이유:
  - 직접 작성한 `.xcodeproj`는 리뷰와 병합이 어렵다
  - 새 도구를 설치하지 않는다
  - CLI로 빌드와 테스트를 재현할 수 있다(GitHub Actions에도 그대로 쓸 수 있다)
- 한계와 대응:
  - 에셋 카탈로그와 앱 아이콘 자동 처리가 없다 → 아이콘은 후속 작업에서 `.icns`를 직접 만든다
  - iOS 앱은 SwiftPM만으로 패키징할 수 없다 → iOS 단계에서 Xcode 프로젝트를 만들고, `MetroPocketCore`를 그대로 재사용한다(사용자 결정 필요)

## 4. 예상 파일 구조
```
apps/macos/
├── Package.swift                      # macOS 14+, targets below
├── Sources/
│   ├── MetroPocketCore/               # UI 없음, iOS에서 재사용
│   │   ├── Models/Journey.swift       # Journey, Leg, LegKind, Stop, HomeStatus, DataSource(.demo/.prim)
│   │   ├── Domain/DepartureRules.swift # recommendedDeparture (−5), MochiState derivation
│   │   ├── Domain/CatchRules.swift    # catchStatus(inMin, walk, margin: 2) → ok/tight/tooLate
│   │   ├── Domain/ServiceTime.swift   # Europe/Paris, service day, +1 next-day flag, DST-safe
│   │   ├── Data/TransitDataProvider.swift      # protocol: places, nearbyStops, journeys, departures
│   │   ├── Data/MockTransitDataProvider.swift  # reads shared/test-fixtures JSON, source = .demo
│   │   ├── Data/PrimTransitDataProvider.swift  # stub: always .notConfigured (PRIM on hold)
│   │   ├── Data/ProviderFactory.swift          # no key or DEMO flag → Mock; never silent fallback
│   │   └── Settings/SettingsStore.swift        # UserDefaults; home address stays on device
│   ├── MetroPocketUI/                 # SwiftUI views (macOS now, mostly reusable on iOS)
│   │   ├── Theme/Palette.swift, Typography.swift, Fonts.swift (CTFontManager register)
│   │   ├── Mochi/MochiSprite.swift    # pixel grids ported from design/assets/mochi-v2.js
│   │   ├── Mochi/MochiView.swift      # Canvas + TimelineView, 2 frames, reduce-motion aware
│   │   ├── Home/HomeView.swift, LCDDeviceView.swift, LastRideCard.swift, NextDepartureCard.swift, TrackView.swift
│   │   ├── Route/RouteView.swift, TimelineRow.swift, RouteStrip.swift
│   │   ├── Settings/SettingsView.swift
│   │   ├── Compact/CompactView.swift
│   │   └── Common/DemoBadge.swift, LineChip.swift, PixelIcon.swift, TimeText.swift (+1)
│   └── MetroPocketMac/                # @main App: WindowGroup + Window("compact"), menu commands
│       ├── MetroPocketApp.swift
│       └── DemoScenarioMenu.swift     # DEMO scenario picker (6 states) for review
├── Resources/
│   ├── Fonts/ (PixelifySans-wght.ttf, PressStart2P-Regular.ttf, OFL-*.txt)
│   └── Localizable.xcstrings (fr, en)
├── Tests/
│   ├── MetroPocketCoreTests/          # Swift Testing
│   └── MetroPocketUITests/            # ImageRenderer snapshots + view-model tests
└── Info.plist
shared/
├── design-tokens/tokens.json          # palette, spacing, radii, type sizes (from DESIGN.md)
├── translations/strings.json          # FR/EN source of truth for all 5 platforms
├── api-contracts/journey.schema.json  # Journey / Leg / HomeStatus JSON Schema
└── test-fixtures/                     # normal, after-midnight, dst-spring, dst-autumn, transfer-fail,
                                       # no-route, permission-denied, api-error, stale-data, unknown
scripts/build-macos-app.sh, scripts/secret-scan.sh (existing)
```

## 5. 구현 순서 (작은 단위 + 단위마다 테스트)
1. `shared/`: 데이터 계약 JSON Schema, fixture 10종, 디자인 토큰, 번역 원본 → 스키마 검증 테스트 (#11)
2. `MetroPocketCore`: 모델, 시간 규칙(+1, DST), 권장 출발 / Mochi 상태 / 탑승 가능 규칙 → 단위 테스트 (#12)
3. Mock provider와 ProviderFactory → fixture 로딩 테스트, "DEMO 표시 강제" 테스트
4. 테마, 폰트 등록, Mochi Canvas(픽셀 데이터 이식) → 스냅샷으로 HTML 버전과 비교
5. 홈(LCD + 카드 2개) → 상태 6종 × FR/EN 스냅샷
6. 경로 상세 타임라인 → 데이터 일치 테스트
7. 설정(저장과 재실행 유지, "연결되지 않음" 표시)
8. 반응형 배치(720 / 1100 기준), Compact 창
9. `.app` 번들 스크립트, 실행 검증, 문서와 Issue 갱신 → PO 검수 요청

## 6. 테스트 계획
| 종류 | 도구 | 내용 |
|---|---|---|
| 단위 | Swift Testing (`swift test`) | Mochi 상태 경계값(31/30/10/9/0/−1분, 경로 출발 후), 권장 출발 = 출발 − 5, 탑승 가능 판단(여유 2 이상 / 0~1 / 음수), 구간 연속성과 총 소요 시간, 자정 넘김(23:49 → 00:07 = 18분), `+1` 표시 조건, DST(2026-03-29, 2026-10-25 Europe/Paris), UNKNOWN에서 시각 없음 |
| 데이터 | Swift Testing | fixture 10종 디코딩, 스키마 필수 필드, `source == .demo`이면 DEMO 표시 필수, PRIM 미설정 시 Mock 선택(몰래 대체 금지) |
| 다국어 | Swift Testing | FR/EN 키 집합 일치, 빈 문자열 없음, 악센트 문자 보존 |
| 설정 | Swift Testing | 저장 → 새 인스턴스에서 읽기(재실행 시뮬레이션), 주소는 UserDefaults에만 있고 저장소 파일에는 없음 |
| 화면 스냅샷 | SwiftUI `ImageRenderer` → PNG | 3개 화면 × 6개 상태 × FR/EN, 창 너비 480 / 800 / 1280, Compact. 결과는 `apps/macos/snapshots/`, 글자 잘림은 육안 검수 |
| 실행 | `scripts/build-macos-app.sh` + `open` | 앱 프로세스 실행, 창 표시, 종료 코드 확인. 실제 창 스크린샷은 화면 기록 권한이 필요하므로, 권한 없이 가능한 ImageRenderer 스냅샷을 기본으로 한다 |
| 오프라인 | 네트워크 없이 실행 | 폰트와 Mock 데이터가 로컬에서만 로드되는지 확인. 앱이 네트워크를 쓰지 않음(PRIM stub) |
| 보안 | `scripts/secret-scan.sh` | push 전 필수, CLEAN일 때만 push |

## 7. 완료 조건 (Definition of Done)
- [x] `swift build`와 `swift test`가 Intel Mac에서 성공한다(실행 로그를 TEST_REPORT에 기록).
- [x] `.app` 번들을 만들고 실행해 메인 창이 뜨고, 앱이 정상 종료된다.
- [x] 홈, 경로 상세, 설정 3개 화면이 Concept D 사양대로 표시된다(스냅샷 증거).
- [x] FR/EN 전환 시 모든 주요 문구가 바뀐다.
- [x] Mochi 6개 상태와 2프레임 애니메이션이 동작하고, "동작 줄이기" 설정을 존중한다. ("동작 줄이기"는 코드 경로만 있음. 시스템 설정을 바꿔 확인하지는 않았다)
- [x] 권장 출발(5분 여유)과 다음 열차 탑승 판단(2분 여유)이 분리되어 있고, `+1` 설명이 보인다.
- [x] DEMO 표시가 모든 화면에 있고, 시뮬레이션 열차에는 "simulée/simulated"가 붙는다.
- [x] UNKNOWN, MISSED, DEADLINE_PASSED가 사양대로 구분된다.
- [x] 설정이 재실행 후에도 유지되고 수정할 수 있다. 주소 검색과 위치 권한은 "연결되지 않음"으로 표시한다.
- [x] 창 크기 변경(최소 480pt)과 Compact 창이 동작한다. (프로그램으로 크기 변경. 마우스로 끄는 조작은 PO 검수)
- [x] 네트워크 요청이 없다. PRIM 실제 연동은 "미완료"로 기록한다.
- [x] 비밀정보 검사 CLEAN 후 commit과 push. README, ROADMAP, AI_WORKFLOW, TEST_REPORT를 갱신한다.
- [x] PO 검수 후 Issue #13을 Done 처리한다(검증하지 않은 항목이 있으면 Done 처리하지 않는다).

## 8. 위험 요소와 결정이 필요한 사항
- **iOS 프로젝트 형식(나중에 결정):** iOS 앱은 Xcode 프로젝트가 필요하다. 직접 작성한 `.xcodeproj`를 쓸지, 프로젝트 생성기(XcodeGen 설치, 승인 필요)를 쓸지 iOS 단계에서 결정한다.
- **실제 창 스크린샷:** `screencapture`에는 화면 기록 권한이 필요하다. 이 권한을 허용할지는 사용자 결정이다(선택). 권한이 없어도 ImageRenderer 스냅샷으로 검증할 수 있다.
- **Compact "항상 위":** NSWindow level 설정으로 가능할 것으로 보이지만 아직 검증하지 않았다. MVP에서는 선택 과제다.
- **iOS 시뮬레이터 버전 차이:** iOS 26.2 SDK와 26.3.1 런타임 조합은 iOS 단계에서 검증한다.
- **시간대:** Mock 시나리오는 고정 시각을 쓰고, 실제 현재 시각 모드는 PRIM 연동 이후에 다룬다.

## 9. 구현 결과 (TASK 006, 2026-11-27)

### 계획과 달라진 점
- **번역:** `Localizable.xcstrings` 대신 `shared/translations/strings.json`을 앱에 넣고 직접 읽는다. 앱 안에서 시스템 언어와 상관없이 FR/EN을 바로 바꾸기 위해서이고, 다른 4개 플랫폼과 같은 원본을 쓴다.
- **화면 이미지:** `ImageRenderer`는 텍스트 입력칸(AppKit 기반)을 그리지 못한다. 그래서 숨긴 창의 `NSHostingView`를 `cacheDisplay`로 저장하는 방식을 쓴다(`MetroPocketSnapshots`).
- **실제 창 이미지:** `screencapture` 대신, 실행 중인 앱이 자기 창을 `cacheDisplay`로 저장한다(`--capture`). 화면 기록 권한이 필요 없다.
- **fixture 기대값:** 각 fixture에 `checkpoints`(시각별 기대 Mochi 상태, 남은 분, 권장 출발, 탑승 배지)를 넣었다. 다른 플랫폼도 같은 기대값으로 테스트한다.
- **MISSED 확인 규칙 추가:** 경로 출발 시각이 지났어도 `isLastOfService`가 아니면 MISSED로 단정하지 않고 UNKNOWN("데이터 갱신 필요")으로 둔다.
- **DEMO 시계:** 시나리오 시각에서 실제 시간과 함께 흐른다(메뉴에서 정지/되돌리기). 상태와 카운트다운은 같은 시계로 계산한다.

### 실제 구조
```
apps/macos/
├── Package.swift                      # swift-tools 6.0, Swift 5 mode, macOS 14+
├── Support/Info.plist                 # io.github.jesuisj.metropocket, fr/en
├── Sources/MetroPocketCore/           # Models/Journey, Domain/{ServiceTime,Rules,HomeStatus},
│                                      # Data/{TransitDataProvider,MockTransitDataProvider(+PRIM stub, factory)},
│                                      # Settings/SettingsStore, Localization/L10n, Resources/{fixtures,translations,tokens}
├── Sources/MetroPocketUI/             # AppModel, MainView(TopBar, Home, tabs, Compact), Theme, Mochi, Home, Route,
│                                      # Settings, Common, Resources/Fonts (OFL)
├── Sources/MetroPocketMac/            # @main App, Window(main/compact), menus, ReviewAutomation
├── Sources/MetroPocketSnapshots/      # offscreen review renderer
├── Tests/MetroPocketCoreTests/        # 54 tests
├── Tests/MetroPocketUITests/          # 22 tests + Golden/mochi-v2-cells.json
└── snapshots/{offscreen,app-tour,relaunch}/
```

### 승인된 디자인(Concept D)과 실제 앱의 차이
| 항목 | 프로토타입 | macOS 앱 | 이유 |
|---|---|---|---|
| 상단 여백 | 브라우저 페이지 | 창 제목 표시줄 영역이 위에 있음 | macOS 표준 창 |
| 검수 툴바(상태/언어/크기) | 페이지 위 어두운 툴바 | 메뉴 막대 "Démo" 메뉴와 단축키 | 앱 화면 안에 검수 도구를 넣지 않음 |
| 시계 | 상태별 고정 시각 | 시나리오 시각에서 흐르는 DEMO 시계 | 실제 앱처럼 상태가 바뀌는지 확인 |
| UNKNOWN 카드 | 노선 칩(M6 › RER A) 표시 | 칩 없음 | 데이터가 없으면 노선도 단정하지 않음 |
| UNKNOWN 설명 | 한 가지 문구 | 원인별 문구(데이터 없음, API 오류, 경로 없음, 위치 거부, 환승 불가) | PRD의 상황 구분 |
| 설정 주소 | 가상 주소가 미리 입력됨 | 빈칸 + 예시(placeholder) | 실제 저장 기능이 있으므로 가짜 값을 저장하지 않음 |
| 수동 출발역 | 입력만 | "DEMO 경로는 고정, 검색에 아직 쓰지 않음" 안내 | 동작하지 않는 기능을 동작하는 것처럼 보이지 않게 |
| 1100pt 이상 카드 | CSS grid | 같은 높이로 맞춘 2열 | 동일 |
| Mochi 크기 | 190 / 112 / 96px | 192 / 112 / 96pt | 픽셀이 정수 배율로 선명하게 그려지도록 |
| 하드웨어 참고안 | 있음 | 앱에는 넣지 않음 | 디자인 참고 자료이며 앱 화면이 아님 |
| Compact "항상 위" | 추후 검토 | 구현하지 않음 | MVP 범위 밖(선택 과제). 후속 작업 |
