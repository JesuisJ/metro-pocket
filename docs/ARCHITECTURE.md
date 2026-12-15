# Métro Pocket — Architecture v0.2

> 2026-12-12 기준. 5개 플랫폼 모두 아래 표의 기술로 구현됐다(DEMO 데이터). 아래 "환경 검사 결과"는 2026-11-26 당시 기록이다.

## 플랫폼 (확정)
| OS | 언어 | UI |
|---|---|---|
| Windows | C# | WinUI 3 |
| Linux | C | GTK 4 / CMake |
| macOS | Swift | SwiftUI |
| Android | Kotlin | Jetpack Compose |
| iOS | Swift | SwiftUI |

사용자 환경: Intel MacBook Pro 2020, macOS Tahoe 26.2 (사용자 제공). 실제 CPU/OS, Xcode/SDK, 디스크, Git/gh, Claude Code, Android 도구 호환성은 검사 필요. Windows/Linux는 해당 OS 또는 CI에서 빌드. CI 성공은 실제 GUI 실행 성공이 아니다.

## 환경 검사 결과 (2026-11-26, TASK 001–002)
확인됨: MacBookPro16,2, Intel x86_64, macOS 26.2 (25C56), RAM 16GB, 남은 디스크 약 113GiB, Command Line Tools 26.2, Swift 6.2.3, Homebrew 7.0.12, Git 2.50.1, gh 2.106.0, CMake 4.1.2, Ninja, .NET SDK 6.0.428, Docker CLI (데몬 꺼짐), XQuartz.
미설치: Xcode, JDK, Android Studio/SDK, GTK 4, Windows/Linux VM.

| OS | 지금 가능한 것 | 차단 요소 |
|---|---|---|
| macOS | CLT + SwiftPM으로 SwiftUI 빌드/실행, Swift Testing (검증됨) | 정식 .app 번들, 에셋 카탈로그, 서명은 Xcode 필요 |
| iOS | 공통 Swift 도메인 로직 작성 | iOS SDK와 시뮬레이터는 Xcode 필요 |
| Android | 코드 작성 가능 (Xcode와 무관) | JDK, Android SDK, 에뮬레이터 미설치 |
| Linux | 코드 작성 가능. Docker로 빌드 가능할 것으로 보임 (미검증) | GTK 4, 실행 환경 (Docker 데몬, XQuartz 또는 VM) |
| Windows | 코드 작성, GitHub Actions windows runner로 빌드 (미검증) | 실제 실행에 Windows PC/VM 필요 |

Intel Mac 주의: 프로젝트 기간에 macOS 26.2를 유지한다 (26.5 이후 Intel Mac에서 Xcode 실행 오류가 있다는 포럼 보고, 미확인).

## 저장소
apps/{windows,linux,macos,android,ios}/
shared/{design-tokens,translations,api-contracts,test-fixtures,expected}/
docs/ 및 .github/workflows/, 루트 CLAUDE.md, README.md, .gitignore, .env.example.
공통 UI 실행 코드 대신 자산/명세/테스트 데이터를 공유한다.

## 데이터 제공처 후보
- PRIM: https://prim.iledefrance-mobilites.fr/
- Navitia v2: https://prim.iledefrance-mobilites.fr/fr/apis/idfm-navitia-general-v2
- Prochains Passages: https://prim.iledefrance-mobilites.fr/en/apis/idfm-ivtr-requete_unitaire
현재 인증, 엔드포인트, 할당량, 이용 약관, 실시간 범위, 막차 검색 기능은 실제 검증되지 않았다. Claude는 공식 문서 및 최소 실제 요청으로 검증하고 날짜와 결과를 기록한다. 키가 없으면 사용자에게 공식 발급 절차만 안내하고 데모 개발을 병행한다.

## 계층
Native UI → 도메인 로직 → 교통 데이터 어댑터 → API 또는 명시적 데모 데이터.
로컬 설정 저장과 OS 위치 서비스는 플랫폼별 구현. 초기에는 별도 서버 없음. 공개 배포 시 키 보호를 위한 프록시 검토.

## 데이터 공급자 분리 (Mock ↔ 실제 API)
PRIM 키 발급이 보류되어 Mock 데이터로 먼저 개발한다. 나중에 UI를 다시 쓰지 않고 실제 API로 바꿀 수 있게 다음처럼 설계한다.
- 각 플랫폼은 같은 이름의 인터페이스를 둔다: `TransitDataProvider`
  - `searchPlaces(query)`, `nearbyStops(coord)`, `journeys(from, to, datetime, represents)`, `departures(stopId)`
- 구현체는 두 가지다.
  - `MockTransitDataProvider`: `shared/test-fixtures/`의 JSON을 읽는다. 네트워크를 쓰지 않는다.
  - `PrimTransitDataProvider`: Navitia와 PRIM을 호출한다. 키가 있을 때만 활성화된다.
- 모든 응답(Journey, HomeStatus)에 `source` 필드(`demo` | `prim`)와 `fetchedAt`을 넣는다.
  - UI는 `source == demo`이면 **항상 DEMO 배지**를 보여준다. 배지를 숨기는 설정은 만들지 않는다.
- 선택 규칙:
  - `.env`의 `METRO_POCKET_DEMO=1`이거나 `PRIM_API_KEY`가 비어 있으면 → Mock
  - 그렇지 않으면 → PRIM
  - PRIM 호출이 실패해도 Mock으로 몰래 전환하지 않는다. 오류나 오래된 데이터 상태를 그대로 보여준다.
- 도메인 로직(막차 계산, 몬스터 상태)은 공급자와 상관없이 같은 코드 경로로 동작한다. Mock fixture로 테스트한다.
- Mock 데이터의 역명과 노선명은 실제 파리 지명을 쓸 수 있다. 다만 시각과 운행 정보는 가상이며, 화면에 DEMO 표시로 실제 정보와 구분한다.

## 공통 데이터 계약 (초안)
Journey: 출발/목적지, 출발/도착 ISO 8601 시각, 구간 목록, 데이터 출처, 갱신 시각, 예정/실시간 여부.
Leg: 교통수단, 노선, 방향, 승하차 지점, 출발/도착 시각.
HomeStatus: 마지막 확인된 귀가 경로, 권장 출발 마감, 남은 초, 상태, 불확실성, 대체 경로.
Claude가 구체적 JSON 스키마와 공통 테스트 fixture를 작성한다.

## 막차 계산
Europe/Paris 시간대와 자정 이후 서비스 날짜/DST 고려. 첫 열차만이 아니라 모든 환승 및 도보 구간이 가능한 마지막 귀가 경로를 검증한다. 경로 출발 시각에 도보가 이미 포함되어 있다면 중복 차감 금지. 별도 안전 여유(초기 후보 5분)를 적용한다. 제한된 API 응답으로 마지막 경로를 확정할 수 없다면 추정/미확인으로 표시한다. 권장 마감 경과와 실제 막차 놓침을 구분한다.

## 보안 및 테스트
키/토큰/실제 주소/위치/개인 로그를 Git, 스크린샷, 빌드 산출물에 노출하지 않는다. 로컬 비밀 설정과 CI secrets 사용. 배포 바이너리 내 키는 비밀로 간주할 수 없다. 공개 전 전체 변경 및 이력 검사. API 호출 제한, 타임아웃, 재시도, 캐시, 오래된 데이터 표시 구현.
공통 fixture: 정상, 자정, DST, 환승 실패, 경로 없음, 권한 거부, API 오류, 오래된 데이터, 언어 전환, 상태 경계값.

## 구현 메모 (TASK 006, macOS)
- 공통 계약: `shared/api-contracts/journey.schema.json` (v1). 공급자는 `TransitScenario`(현재 시각, 데이터 상태, 경로, 다음 출발)를 돌려주고, 화면 상태(`HomeStatus`: Mochi, 카운트다운, 탑승 배지)는 각 플랫폼이 같은 규칙으로 계산한다.
- fixture 10종의 `checkpoints`가 기대 결과다. 다른 플랫폼은 이 값을 그대로 테스트한다.
- `condition != ok`, 경로 없음, 환승 불가, 시각 없음 → UNKNOWN(시각 표시 없음). 출발이 지났지만 마지막 경로로 확인되지 않음 → UNKNOWN(`notLast`). 확인된 마지막 경로의 출발이 지남 → MISSED.
- 오래된 데이터: 10분 초과 시 경고(상태 계산은 유지).
- `MetroPocketCore`는 UI 의존성이 없어 iOS에서 그대로 재사용할 수 있다.

## 구현 메모 (TASK 007, iOS)
- iOS 앱(`apps/ios/MetroPocketiOS.xcodeproj`)은 `apps/macos`의 Swift Package를 **로컬 패키지로 참조**한다. `MetroPocketCore`(로직, 데이터, 번역)와 `MetroPocketUI`(디자인 시스템과 화면 부품)를 복사하지 않고 같은 소스를 쓴다.
- 패키지 위치는 옮기지 않았다. 옮기면 macOS 빌드 스크립트, 테스트 경로, 문서를 모두 바꿔야 한다. 이번 작업에서는 위험만 늘고 기능상 이득이 없다고 판단했다. 이름이 `apps/macos`인 점은 알고 있다. 나중에 `packages/`로 옮길 수 있다(후속 작업).
- `MetroPocketUI`는 AppKit 대신 CoreText로 폰트를 만들어 macOS와 iOS에서 함께 빌드된다. iOS 전용 화면 구성(`IOSRootView`: 하단 탭, Safe Area, 키보드, Demo 도구)은 `#if os(iOS)`로 분리했다.
- Xcode 빌드 결과물은 기본 DerivedData(`~/Library/Developer/Xcode/DerivedData`)에 둔다. 저장소가 iCloud로 동기화되는 Desktop에 있어서, 저장소 안에 빌드하면 iCloud가 붙인 파일 속성 때문에 코드 서명이 실패한다.

## 공통 규칙 검증 구조 (TASK 011-B)
- **규칙 원문:** [RULES_REFERENCE.md](RULES_REFERENCE.md). 명세에 없던 경계 3개의 결정도 여기 있다.
- **독립 기준 구현:** `scripts/reference-sweep.py`(Python 표준 라이브러리). 앱 코드가 아니라 문서 규칙에서 작성했다.
- **기준 결과:** `shared/expected/sweep.txt`(1,359줄, LF 고정 `.gitattributes`). 4개 Core는 이 결과와 줄 단위로 비교한다.
  - Swift `SweepTests`, Kotlin `SweepTest`, C `/rules/sweep-matches-reference`, C# `SweepMatchesIndependentReference`
- **리소스 검사:** `scripts/check-shared-resources.py`가 번역, 토큰, fixture 목록, 기준 결과의 일관성을 확인한다.

| 구분 | macOS · iOS | Android | Linux | Windows |
|---|---|---|---|---|
| Core | Swift `MetroPocketCore` (공유) | Kotlin `:core` | C `apps/linux/core` | C# `MetroPocket.Core` |
| 공통 데이터 | `sync-shared.sh` 복사본(바이트 동일 검사) | 빌드 시 assets로 복사 | 빌드 시 복사 | 빌드 시 연결 |
| 설정 저장 | UserDefaults | SharedPreferences (MODE_PRIVATE) | `~/.config/metro-pocket/settings.ini` (0600, 폴더 0700) | `%LOCALAPPDATA%\MetroPocket\settings.json` (사용자·SYSTEM·Administrators만 허용, CI 검사) |
| 로그 | 주소·역을 쓰지 않음 | 〃 | 〃(검사) | 〃(GUI 검사 `logs_have_no_places`) |

## CI (TASK 011-C)
| workflow | runner | 내용 |
|---|---|---|
| `shared.yml` | ubuntu-24.04 | 기준 sweep(UTC·Seoul·New York), 번역·토큰·fixture 검사 |
| `apple.yml` | macos-15 | macOS `swift test` + `.app` 빌드, iOS 시뮬레이터 XCUITest |
| `android.yml` | ubuntu-24.04 | core 테스트, 디버그·테스트 APK, APK 내용. Gradle 의존성 SHA-256 검증 |
| `linux.yml` | ubuntu-24.04 | Docker(Ubuntu 24.04, digest 고정) 안에서 빌드, ctest, sanitizer, Valgrind, sweep 음성 검사, GTK 4 앱 |
| `windows.yml` | windows-2025 + ubuntu-24.04 | 공통 로직, sweep 음성 검사(Ubuntu), WinUI 3 빌드, ZIP, 실제 앱 GUI 검사 3회 |
| `secrets.yml` | ubuntu-24.04 | 모든 push·PR: 비밀정보 검사(전체 이력) + 가짜 키 자체 검사 (TASK 011-E) |
| `pages.yml` | ubuntu-24.04 | 시연 페이지·스크린샷 변경 시 main에서만: allow-list 사이트 빌드·공개 범위 검사(`scripts/build-pages.py`) → GitHub Pages 배포. 배포 job만 `pages: write`, `id-token: write` (TASK 014-D) |

- **공통 원칙:**
  - 토큰 권한은 `contents: read`이고, secrets는 쓰지 않는다.
  - Action은 GitHub 공식 Action만 쓰고 commit SHA로 고정한다.
  - 모든 job에 timeout이 있고, 같은 브랜치의 이전 실행은 concurrency로 취소한다.
- `shared/**`와 `.gitattributes` 변경은 5개 플랫폼 workflow를 모두 실행한다.
- **CI에서 못 하는 것:**
  - 실제 기기와 화면 낭독기
  - (TASK 015에서 Android 에뮬레이터 UI 테스트와 Linux 전체 앱 검사 109개를 CI로 옮겼다)

## CI/CD (TASK 015)
- **진입점은 `ci.yml` 하나다.** 모든 PR과 main push에서 실행된다.
  - `changes` job이 `scripts/ci-changes.py`로 필요한 영역을 고른다. 이 스크립트의 self-test가 먼저 돈다.
  - 영역 workflow(`shared`, `apple`, `android`, `linux`, `windows`, `demo-page`)는 `workflow_call`로 호출된다. 비밀정보 검사(`secrets.yml`)는 항상 호출된다.
  - `quality gate` job(`if: always()`)은 필요한 영역이 모두 `success`이고 나머지가 `skipped`일 때만 통과한다.
- **main ruleset:** PR 필수, 필수 검사 `quality gate`, 리뷰 0명, force push·삭제 금지, 우회 주체 없음.
- **새 CI job:**
  - `android / ui-emulator`: Ubuntu + KVM, `system-images;android-36;default;x86_64`(pixel_7, swiftshader). `scripts/ci-android-emulator.sh`가 부팅 후 기존 `scripts/test-android.sh`를 그대로 실행한다.
  - `linux / full-gui`: Docker 안 Xvfb만 사용(`MP_NO_VNC=1`, VNC 서버·포트·비밀번호 없음), `scripts/test-linux-app.sh` 109개.
  - `demo-page.yml`: 원본 페이지와 빌드된 Pages 사이트에 76개 검사.
  - `android-deps.yml`: main에서만 `contents: write`로 Gradle 의존성 그래프 제출. PR·브랜치는 읽기 전용 생성만.
- **테스트 artifact:** 검사를 통과한 빌드만 올린다(`scripts/ci-artifact-info.py`가 `ARTIFACT-INFO.txt` 작성). PR 3일, main 14일, 로그 7일.
- **CI 안정화:** Gradle warm-up(다운로드만 재시도), runner 전용 Maven Central 미러(`scripts/ci-gradle-init.gradle`, SHA-256 검증 유지), System UI ANR 시 에뮬레이터 1회 재부팅, iOS 시뮬레이터 Home 입력 누락 시 1회 재입력. 테스트 자체는 다시 돌리지 않는다.
- 자세한 사용법: [CI_CD_GUIDE.md](CI_CD_GUIDE.md)
