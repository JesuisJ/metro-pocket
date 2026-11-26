# Métro Pocket — Architecture v0.1

## 플랫폼 후보 (환경 검사 후 확정)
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
shared/{assets,design-tokens,translations,api-contracts,test-fixtures}/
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
