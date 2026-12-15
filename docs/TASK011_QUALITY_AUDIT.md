# TASK 011-A — 5개 플랫폼 통합 품질 조사 (2026-12-12)

- 기준: `origin/main` `c3c2697`. TASK 010-E 변경(Windows GUI probe의 클립보드 검사)은 별도 브랜치에 있다.
- 조사 방법:
  - 저장소 코드와 문서를 직접 읽고, 공통 데이터의 바이트 비교, 번역 키 비교, 설정 저장·로그·접근성 코드 검색을 했다.
  - 플랫폼별 기존 증거 스크린샷을 비교했다.
  - 조사만 했고 앱 코드는 바꾸지 않았다.
- 참고 자료의 한계: 요청에 언급된 "기존 통합 검수 페이지와 이전에 발견한 14개 문제"는 이 저장소, 원격 브랜치, 로컬 세션 기록, 다운로드 폴더 어디에서도 찾지 못했다. 그래서 그 목록과 하나씩 대조하지 못했고, 아래 결과는 현재 main을 처음부터 다시 조사한 것이다.

## 1. 5개 플랫폼 비교표

| 항목 | macOS | iOS | Android | Linux | Windows |
|---|---|---|---|---|---|
| 기술 | Swift + SwiftUI | Swift + SwiftUI (macOS와 같은 Core·UI 패키지) | Kotlin + Compose | C11 + GTK 4 | C# + WinUI 3 |
| 3개 화면 · Mochi 6상태 · DEMO 14개 · FR/EN | 구현 | 구현 | 구현 | 구현 | 구현 |
| 공통 fixture 10개 | `sync-shared.sh` 복사본(현재 바이트 동일, 불일치 시 테스트 실패) | macOS와 공유 | 빌드 시 `shared/`에서 복사 | 빌드 시 `shared/`에서 복사 | 빌드 시 `shared/`에서 연결 |
| 번역 `strings.json` (FR 118 = EN 118 키) | 같은 파일 | 같은 파일 | 같은 파일 | 같은 파일 | 같은 파일 |
| 디자인 토큰 `tokens.json` | 같은 파일 | 같은 파일 | 같은 파일 | 같은 파일(CSS 색 이름으로 변환) | 같은 파일 + Mochi 팔레트 상수 |
| 계산 규칙 검증 | checkpoint 29개 + Core 테스트 | macOS와 같은 Core | checkpoint 29개 + core 65 | checkpoint 29개 + 46 | checkpoint 29개 + 77, sweep 1,359줄 해시 |
| 시간대 | Europe/Paris 고정 | 〃 | 〃 | 〃 | 〃(4개 PC 시간대에서 sweep 일치) |
| 설정 저장 | UserDefaults | UserDefaults | SharedPreferences (MODE_PRIVATE) | `~/.config/metro-pocket/settings.ini` 0600 | `%LOCALAPPDATA%\MetroPocket\settings.json` |
| 로그에 장소 기록 | 없음(코드 검색) | 없음(코드 검색) | 없음(코드 검색) | 없음(검사 포함) | 없음(GUI 검사 `logs_have_no_places`) |
| PRIM 준비 | provider 추상화 + PRIM stub(NotConfigured) | 〃 | 〃 + 환경 변수 선택 | 〃 | 〃 |
| 데스크톱 레이아웃 | Concept D와 거의 같음(왼쪽 탭, Compact 버튼, 시간 비율 경로 띠) | 모바일(하단 탭) | 모바일(하단 탭) | 오른쪽 탭, 초 단위 시계, “Résumé” 칩 띠 | Linux와 같은 구조 |
| DEMO 배지 | 진한 녹색 바탕(Concept D) | 〃 | 〃 | alert 색 테두리 | alert 색 테두리 |
| Compact Mode | 구현 | 없음 | 없음 | 없음 | 없음 |
| 접근성 코드 | label·value 16 + identifier 17 | macOS와 공유 | semantics·contentDescription 48 | accessible 속성 14 | AutomationProperties 27 |
| 자동 UI 검사 | 스냅샷 UI 테스트 22 | XCUITest 6 | 에뮬레이터 UI 테스트 8 | 앱 검사 94 | GUI 검사 200(010-E: 204) × 3 |
| CI | 없음(로컬) | 없음(로컬) | 없음(로컬) | GitHub Actions `linux.yml` | GitHub Actions `windows.yml` |
| 사용자 검수 | 승인 | 승인 | 승인 | 승인 | 자동 검증만 승인, 실제 PC·시각 검수 대기 |
| 실제 기기 | Mac 실행 | 시뮬레이터만 | 에뮬레이터만 | Docker + VNC만 | CI runner만 |

## 2. 발견한 문제

구분: **버그**(잘못 동작), **검증 부족**(동작은 하지만 증거 없음), **미구현**(범위 밖이거나 아직 안 함), **플랫폼 차이**(의도했거나 허용 가능한 차이), **문서**.

P0(보안·데이터 손실·실행 불가)와 P1(핵심 기능 오류)에 해당하는 문제는 찾지 못했다. 공통 계산은 5개 구현이 같은 fixture checkpoint 29개를 통과하고, 비밀정보 검사도 CLEAN이다.

| ID | 우선순위 | 구분 | 문제 | 근거 | 영향 | 수정 방향 | 필요 환경 | 작업량 |
|---|---|---|---|---|---|---|---|---|
| Q-01 | P2 | 검증 부족 | macOS·iOS·Android에 CI가 없다 | `.github/workflows`에 linux·windows만 있음. Issue #19 OPEN | 공통 파일(`shared/`) 변경 시 세 플랫폼 회귀를 로컬에서만 잡는다 | macOS runner로 `swift test`와 iOS 시뮬레이터 빌드, Ubuntu로 Android core 테스트와 APK 빌드 | GitHub Actions(공개 저장소 무료 runner) | M |
| Q-02 | P2 | 검증 부족 | 시간 계산 sweep(1,359줄 해시)은 C#에서만 비교한다. Swift·Kotlin·C는 checkpoint 29개만 같다 | `expected-sweep.sha256`은 Windows 테스트에만 있음 | checkpoint 사이 시각(경계 ±1분, DST)에서 플랫폼 간 차이가 숨어 있을 수 있다 | 4개 Core가 같은 형식으로 sweep을 출력하고, 같은 해시와 비교하는 테스트 추가 | 로컬 + CI | M |
| Q-03 | P2 | 플랫폼 차이(디자인) | DEMO 배지가 Linux·Windows에서만 alert 색 테두리다(Concept D와 macOS·iOS·Android는 진한 녹색 바탕) | 스크린샷 비교 | 같은 브랜드에서 배지 모양이 둘로 나뉨. alert 색은 “경고” 의미라 오해 소지 | 토큰 기준(진한 녹색 바탕)으로 맞추는 작은 스타일 수정. 사용자 시각 검수 결과를 보고 결정 | Linux Docker, Windows CI | S |
| Q-04 | P2 | 플랫폼 차이(디자인) | 넓은 레이아웃 하단 띠가 Linux·Windows에서는 정류장 칩 목록(“Résumé”)이고 macOS는 시간 비율 막대(Concept D)다 | 스크린샷 비교 | 넓은 창에서 정보 구조가 다름 | 주요 레이아웃 변경이라 이번에는 보류. 사용자 시각 검수 후 결정 | — | M |
| Q-05 | P3 | 플랫폼 차이 | Linux·Windows는 탭이 오른쪽이고 시계에 초가 표시된다(Concept D는 왼쪽 탭, 분 단위) | 스크린샷 비교 | 작음. 초 표시는 DEMO 시계 일시정지(“II”) 확인에 도움 | 허용 여부를 사용자가 결정 | — | S |
| Q-06 | P3 | 미구현 | Compact Mode는 macOS에만 있다 | DESIGN.md 사양, 앱 코드 | 사양과 구현 범위가 다름 | 범위 밖 유지(지시대로 구현하지 않음). 문서에 “macOS 전용”으로 명시 | — | S(문서) |
| Q-07 | P2 | 검증 부족 | 화면 낭독기(VoiceOver·TalkBack·Orca·Narrator)로 실제 읽어 본 플랫폼이 없다. 접근성 코드 양도 플랫폼마다 크게 다르다 | 코드 검색 결과(14~48곳) | 시각 장애 사용자의 사용 가능성 미확인 | 플랫폼별로 필수 요소(카운트다운, Mochi 상태, 버튼, 입력 칸)의 이름을 비교하는 자동 검사 추가 | 각 플랫폼 테스트 환경 | M |
| Q-08 | P2 | 검증 부족 | 실제 기기 검수가 macOS 외에는 없다(iPhone, Android 기기, Linux PC, Windows PC) | 각 MVP 문서 | HiDPI, IME, 실제 키보드, 성능 미확인 | 사용자 기기 확보 시 후속 검수. 자동 검증을 실제 기기 검수로 기록하지 않음 | 실제 기기 | — |
| Q-09 | P3 | 문서 | README 수치가 현재 코드와 다르다 | README 107행 “Swift 자동 테스트 76개”(현재 78), 109행 “XCUITest 4개”(현재 6). 96행 Windows “실제 API” 칸이 “검수 대기”(다른 플랫폼은 “미검증”) | 문서 신뢰도 | 011-D에서 수치와 표 정리 | — | S |
| Q-10 | P3 | 유지보수 | 플랫폼별로 번역 키 118개 중 29~39개를 쓰지 않는다 | 키 이름 검색 | 죽은 키인지, 빠진 기능인지(Compact 등) 구분되지 않음 | 키별 사용 플랫폼 표를 만들고, 쓰지 않는 키에 용도를 표시하는 검사 추가 | 로컬 | S |
| Q-11 | P3 | 검증 부족 | 설정 파일 보호 수준이 플랫폼마다 다르고 일부는 검증하지 않았다 | Linux는 0600을 테스트함. Windows는 `%LOCALAPPDATA%` 상속 ACL을 확인하지 않음. macOS·iOS·Android는 OS 기본 보호 | 집 주소(개인정보)가 평문으로 저장됨. 로컬 전용이라 위험은 낮음 | Windows GUI 검사에 ACL 확인 추가, 개인정보 저장 방식을 문서 한 곳에 정리 | Windows CI | S |
| Q-12 | P3 | 미구현 | Windows ZIP은 코드 서명이 없고, 빌드마다 해시가 달라진다(재현 가능 빌드 아님) | WINDOWS_REVIEW.md | SmartScreen 경고, 배포 신뢰도 | 정식 배포 TASK에서 서명과 결정적 압축을 검토(인증서 비용 가능) | — | M |
| Q-13 | P3 | 검증 부족 | Linux의 ô 입력과 Mac↔Linux 복사·붙여넣기는 사용자 검수에서 일부만 확인됐다 | LINUX_MVP.md 134·167행 | 작음 | Linux 앱 검사에 클립보드 왕복 추가(Windows 010-E와 같은 방식) | Linux Docker | S |
| Q-14 | — | 미구현 | PRIM 실제 연동이 없다. 5개 플랫폼 모두 provider 추상화와 PRIM stub(요청 없음, NotConfigured)까지만 있다 | Providers 코드, Issue #21·#22·#23 blocked | 실제 데이터 없음(DEMO 표시로 명확히 안내) | 후속 TASK: 키 발급(사용자) → 응답을 공통 스키마로 변환 → 출처 표기 확정 | PRIM 계정(사용자) | L |

작업량: S = 반나절 이하, M = 1~2일, L = 3일 이상(AI 작업 기준 추정).

## 3. 다음 TASK 계획

### TASK 011-B — 버그 수정 및 품질 개선
- **범위:**
  - Q-02 sweep 4개 Core 통일
  - Q-07 접근성 이름 자동 비교
  - Q-10 번역 키 사용 표
  - Q-11 Windows 설정 ACL 확인
  - Q-13 Linux 클립보드 검사
  - Q-03(DEMO 배지)과 Q-05는 사용자 결정 후에만 진행한다.
  - Q-04(경로 띠)와 Compact Mode는 제외한다.
- **의존성:** 사용자 승인. Q-03·Q-05는 사용자 시각 검수 결과.
- **테스트 기준:**
  - 4개 Core의 sweep 해시가 모두 같아야 한다.
  - 기존 테스트가 줄어들지 않아야 한다.
  - 각 플랫폼 앱 검사가 통과해야 한다.
- **완료 조건:** 위 항목 모두 커밋되고, 플랫폼별 테스트 결과가 TEST_REPORT에 기록된다.

### TASK 011-C — 전체 플랫폼 회귀 테스트 및 CI 정비
- **범위:**
  - Q-01: macOS·iOS·Android CI workflow를 추가한다. Action은 SHA로 고정하고 권한은 읽기 전용으로 둔다.
  - `shared/` 변경 시 5개 플랫폼 CI가 모두 실행되도록 경로 조건을 정리한다.
  - 마지막에 전체 회귀를 한 번 실행한다.
- **의존성:** 011-B가 끝나야 한다. macOS runner는 공개 저장소에서 무료지만 시간이 길어 실행 횟수를 최소화한다.
- **테스트 기준:**
  - 5개 workflow가 main에서 모두 성공해야 한다.
  - GUI 검사가 있는 플랫폼은 기존 기준(Windows 3회 연속 등)을 유지한다.
- **완료 조건:** 5개 플랫폼 CI가 성공하고, Issue #19를 닫는다.

### TASK 011-D — README 및 프로젝트 문서 통합
- **범위:**
  - Q-09 수치 정정
  - Q-06 Compact Mode 범위 명시
  - 플랫폼별 검증 수준을 한 표로 정리(자동 검증 / 사용자 검수 / 실제 기기)
  - 개인정보 저장 방식 정리
  - 데이터 출처·라이선스 섹션 유지
- **의존성:** 011-C 결과 수치를 반영한다.
- **테스트 기준:** 문서 속 수치와 링크를 실제 테스트 결과·파일과 대조해 불일치가 없어야 한다.
- **완료 조건:** README·ROADMAP·TEST_REPORT·AI_WORKFLOW가 서로 일치하고, 비밀정보 검사 CLEAN 후 push한다.

### 후속 TASK로 분리
- PRIM API 실제 연동(Q-14): Issue #21 키 발급 이후
- 정식 배포와 코드 서명(Q-12)
- 포트폴리오 제작
- Compact Mode 확장
- 실제 기기 검수(Q-08)

## 4. 처리 결과 (TASK 011-B·011-C)

| ID | 상태 | 내용 |
|---|---|---|
| Q-01 | 해결 | `apple.yml`(macOS·iOS), `android.yml`, `shared.yml` 추가, 5개 workflow 성공(TEST_REPORT 011-C). Android 에뮬레이터 UI 테스트는 로컬 전용 |
| Q-02 | 해결 | 4개 Core 모두 독립 기준 `shared/expected/sweep.txt`(1,359줄)와 줄 단위로 비교. [RULES_REFERENCE.md](RULES_REFERENCE.md) |
| Q-03·Q-04·Q-05 | 보류(지시대로) | 사용자 시각 검수 후 결정 |
| Q-06 | 해결(문서) | README에 Compact Mode는 macOS 전용이라고 명시 |
| Q-07 | 일부 해결 | iOS·Android·Windows에 이름 검사 추가. Linux는 TASK 011-E(#28)에서 GTK 접근성 이름 자동 검사 추가. macOS 자동 검사 없음. 실제 화면 낭독기(VoiceOver·TalkBack·Orca·Narrator)는 모든 플랫폼에서 미검증 |
| Q-08 | 미해결 | 실제 기기 필요 |
| Q-09 | 해결 | README 수치를 최신 실행 결과로 정정 |
| Q-10 | 해결 | 키 사용 표 자동 생성([SHARED_RESOURCES.md](SHARED_RESOURCES.md)). 미사용 키 4개는 삭제하지 않음 |
| Q-11 | 해결 | Windows 기본 설정 파일 ACL 검사 추가 |
| Q-12·Q-14 | 범위 밖 | 정식 배포·PRIM 연동 금지 지시 |
| Q-13 | 일부 해결 | Linux 앱 안 클립보드 왕복 검사 추가. Mac↔Linux(VNC) 사용자 확인은 그대로 |
