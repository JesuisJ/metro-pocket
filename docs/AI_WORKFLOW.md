# Métro Pocket — AI Workflow Log

## 학습 목표
사용자가 코드를 직접 작성하지 않고 AI를 활용해 요구사항 정의, 작업 분해, 도구 연동, 디자인 비교, 검수, 오류 수정, 테스트, 공개까지 경험한다.

## 역할 분담
Product Owner: 제품 선택, 화면 검수, 업무 지시, 권한 승인.
ChatGPT: 기획, 프롬프트 설계, 결과 분석 및 다음 지시 지원.
Claude Code: 파일 생성/수정, 실행, 테스트, Git 및 문서 관리.

## 초기 기록 (2026-11-26)
- STEP 1: 인스타그램 스마트 교통 키링 레퍼런스 분석. 실제 내부 구현/통신 방식은 미확인.
- STEP 2: 막차 + 실시간 교통 + 귀가 도우미 통합. Métro Pocket, 다마고치풍 몬스터, LCD 그린, FR/EN, 실제 데이터 우선, 3개 화면 선택.
- STEP 3: Physical Device / Full LCD / Modern Retro 세 가지 디자인 시안 제작을 Claude에게 위임.
- STEP 4: 5개 네이티브 스택 후보, PRIM API 후보, monorepo, macOS 우선 개발. 사용자가 Tahoe 26.2 제공. 실제 환경/API 검증 전.
- STEP 5: ChatGPT가 6개 초기 Markdown 문서 작성. Claude 개발은 아직 시작하지 않음.

## 프롬프트 작성 원칙
역할 + 맥락 + 목표 + 제약 + 완료 기준 + 보고 형식.
큰 목표를 작은 작업으로 분리하고 결과물을 검수한다. 디자인 피드백은 스크린샷과 구체적인 변경 요청으로 전달한다. 실패 시 오류 원문과 재현 조건을 제공하고 AI가 수정/재검증하도록 한다.
새 세션에서는 저장소 문서와 현재 Git 상태를 읽도록 한다.

## 작업 기록 템플릿 (매 작업 추가)
- 날짜/작업 ID:
- 사용자 지시 (비밀정보 제거):
- AI 도구/모델 (확인 가능한 경우):
- 목표 및 완료 기준:
- AI가 제안한 대안/결정:
- 변경 파일/commit:
- 실행 및 테스트 증거:
- 사용자 검수 및 피드백:
- 실패/차단 요소:
- 다음 지시:
- 배운 AI 활용 기술:

## 1차 컨펌에서 보여줄 것
초기 요구사항 → 디자인 3안 → 선택 및 수정 → AI 구현 → 오류 해결 사례 → 테스트 결과 → GitHub 공개 기록.
토큰 사용량은 실제 확인 가능한 경우에만 기록한다. 사용량을 추정하여 사실처럼 제시하지 않는다. 공개 로그에는 인증 정보나 개인 주소/위치를 포함하지 않는다.

## 작업 기록

### 2026-11-26 / TASK 001 — 프로젝트 분석 및 개발 환경 조사
- 사용자 지시: CLAUDE.md와 docs 문서를 읽고 개발 환경을 조사한다. 구현, 설치, 설정 변경, 저장소 생성은 금지.
- AI 도구/모델: Claude Code 2.1.332, Claude Opus 5.5
- 목표 및 완료 기준: 프로젝트 이해 내용, 설치된 도구, 필요한 도구, 차단 요소, 구축 순서, 승인 필요 항목을 한국어로 보고한다.
- 확인된 환경: MacBook Pro 2020 (MacBookPro16,2), Intel Core i5 4코어, x86_64, RAM 16GB, macOS 26.2 (25C56), 남은 디스크 약 113GiB
- 설치됨: Command Line Tools 26.2, Swift 6.2.3, macOS SDK 26.2, Homebrew 7.0.12 (/usr/local), Git 2.50.1 (전역 이름/이메일 설정됨), CMake 4.1.2, Ninja 1.12.1, pkg-config, .NET SDK 6.0.428, Docker CLI 29.2.1 (데몬 꺼짐), Python 3.13.3, Node 20.19.5
- 설치 안 됨: Xcode.app, iOS 시뮬레이터, GitHub CLI(gh), Java/JDK, Android Studio, Android SDK, GTK 4, Windows/Linux 가상머신
- 변경 파일: docs/ROADMAP.md, docs/AI_WORKFLOW.md (기록만 변경, 코드 없음)
- 실행 증거: sw_vers, uname, system_profiler, df, xcode-select, swift, brew, git, dotnet, docker, pkg-config 등 읽기 전용 명령 실행
- 차단 요소: Xcode가 없어 SwiftUI 앱 번들과 iOS 빌드를 진행할 수 없음. Android 도구 없음. Windows와 Linux GUI는 실제 실행 환경이 없음. Git 저장소가 아직 초기화되지 않음
- 다음 지시: 설치 및 계정 작업에 대한 사용자 승인 대기

### 2026-11-26 / TASK 002 — Git 및 GitHub 환경 구축
- 사용자 지시: Git 초기화, gh 설치, 인증 확인, .gitignore, README 초안, 첫 로컬 commit, 문서 갱신. 공개 저장소 생성과 push는 금지.
- 사용자 피드백 반영: TASK 001이 "Xcode 미설치 = 전 플랫폼 차단"처럼 보고된 부분을 수정했다. 플랫폼별 차단 요소를 따로 정리하고 CLT 기반 macOS 프로토타입 가능성을 실제로 시험했다.
- AI 도구/모델: Claude Code 2.1.332, Claude Opus 5.5
- 결정: 기본 브랜치 main. .env.example 추가 (키 자리만 있음). TEST_REPORT.md 생성.
- 변경 파일: .gitignore, .env.example, README.md, docs/TEST_REPORT.md, docs/ARCHITECTURE.md, docs/ROADMAP.md, docs/AI_WORKFLOW.md
- 실행 및 테스트 증거: docs/TEST_REPORT.md 참고 (SwiftUI 빌드/실행 성공, Swift Testing은 경로 옵션을 붙여 성공)
- 비밀 검사: commit 전 grep으로 키/토큰/이메일 패턴 검사
- 차단 요소: GitHub 로그인은 사용자 인증 필요. 전역 Git 이메일이 개인 주소이므로 공개 push 전에 GitHub noreply 주소로 바꿀지 결정 필요
- 다음 지시: GitHub 로그인, 작성자 이메일 결정, 공개 저장소 생성 승인
- 배운 AI 활용 기술: AI의 보고 중 과장된 결론을 PO가 지적하면, AI가 실제 실험으로 다시 검증한다

### 2026-11-26 / TASK 003 — 환경 최종 검증, GitHub 공개, API 조사
- 사용자 지시: Xcode·gh 검증, noreply 이메일로 commit 수정, MIT 라이선스, README, 비밀정보 검사 후 Public 저장소 생성과 첫 push, PRIM API 조사, 문서 갱신
- AI 도구/모델: Claude Code 2.1.332, Claude Opus 5.5 (웹 읽기는 web-fetch 보조 에이전트 사용)
- 결정:
  - 프로젝트 로컬 Git 이름을 GitHub 아이디로, 이메일을 noreply로 설정했다 (전역 설정은 그대로)
  - 첫 commit은 amend로 작성자를 수정했다. 아직 push 전이었으므로 이력 재작성 문제가 없다
  - LICENSE 저작권자는 GitHub 아이디로 적었다 (실명 대신)
- 발견:
  - Xcode가 ~/Downloads에 있고 xcode-select가 아직 CLT를 가리킨다
  - iOS 시뮬레이터 런타임이 설치되어 있지 않다
- API 조사: PRIM 사이트가 자동 읽기에 403을 돌려주었다. AI가 브라우저로 위장해 다시 받으려는 시도는 권한 정책에 의해 거부되었고, 우회하지 않았다. 대신 doc.navitia.io와 transport.data.gouv.fr 같은 공식 대체 출처를 쓰고, 출처마다 신뢰도를 표시했다
- 변경 파일: LICENSE, README.md, docs/API_RESEARCH.md, docs/TEST_REPORT.md, docs/ROADMAP.md, docs/AI_WORKFLOW.md
- 차단 요소: PRIM 키 없음. 약관 원문을 직접 읽지 못함. 쿼터 수치가 출처마다 다름
- 배운 AI 활용 기술: 출처를 직접 못 읽었을 때 "확인 / 검색 요약 / 미확인"을 구분해서 기록한다. 서로 다른 출처가 충돌하면 보수적인 값으로 설계한다

### 2026-11-26 / 추가 요구사항 — README 한국어화
- 사용자 지시: README를 한국어로 바꾸고 11개 항목을 포함한다. AI 실험 프로젝트라는 점을 명시하고, 미구현 기능은 "개발 예정"으로 표시한다. CLAUDE.md에 규칙을 추가하고 commit 및 push한다
- 변경 파일: README.md, CLAUDE.md (README 규칙 섹션), docs/AI_WORKFLOW.md
- 검증: push 전에 전체 이력의 비밀정보와 개인정보를 다시 검사했다

### 2026-11-26 / TASK 003-B & TASK 004 — 환경 마무리, GitHub 관리, 디자인 시안
- 사용자 지시: Xcode/iOS 시뮬레이터 검증, GitHub Project/Issues 구성, PRIM 보류 및 Mock 설계, 문서 언어 규칙, 디자인 3안 HTML 프로토타입 제작. 앱 구현은 금지
- AI 도구/모델: Claude Code 2.1.332, Claude Opus 5.5. 검증에는 로컬 Google Chrome headless를 사용(임시 프로필)
- 결정:
  - iOS 런타임은 Intel에서 실행되는 Universal 변형을 선택했다
  - Issue 23개 생성. 실제 검증된 6개만 닫았다
  - Mock/PRIM 공급자를 `TransitDataProvider` 인터페이스로 분리하고, `source` 필드로 DEMO를 강제 표시한다
- 디자인:
  - 공통 `core.js`(i18n, DEMO 시나리오, 몬스터 픽셀 생성기)와 시안별 HTML 3개, 비교용 `index.html`
  - DEMO 시나리오는 자정을 넘는 귀가(00:07 권장, 00:12 막차)
- 검수와 수정:
  - 스크린샷을 직접 보고 버그 4건을 찾았다(합자로 인한 글자 깨짐, 노선 칩 글자색, 몬스터 배 패치, DEMO 칩 줄바꿈)
  - 자동 테스트로 추가 결함 3건을 찾았다(그중 1건은 앞의 수정이 만든 회귀)
  - 수정 후 73/73 통과
- 실패/보류:
  - 시뮬레이터 부팅 미검증(Data Migration Failed)
  - GitHub Project 생성은 `project` 권한이 필요해서 대기
  - Xcode `.xip`이 사라진 상태로 발견됐다(Claude가 삭제하지 않음)
- 배운 AI 활용 기술: AI가 만든 UI는 스크린샷을 직접 보고 검수하고, 자동 상호작용 테스트로 회귀를 잡는다. 한 가지 수정(줄바꿈 금지)이 다른 화면을 깨뜨릴 수 있다

### 2026-11-26 / TASK 005 (+ TASK 003-B 후속) — GitHub Project, 시뮬레이터 재시도, Concept D
- 사용자 지시:
  - GitHub Project 보드 구성
  - 시뮬레이터 오류를 비파괴적인 방법으로 재시도
  - A·B·C를 통합한 Concept D 제작(작은 픽셀 글자 문제 개선, 기존 테스트 유지 + D 테스트 추가)
  - 문서와 GitHub 갱신
  - 앱 구현은 최종 승인 후
- AI 도구/모델: Claude Code 2.1.332, Claude Opus 5.5. 검증에는 로컬 Chrome headless(네트워크 차단)를 사용
- 결정:
  - Project Status에 Blocked 옵션 추가, Priority와 Platform 필드 생성
  - 기존 A·B·C 파일과 `core.js`는 수정하지 않았다. D는 `concept-d.js`와 `mochi-v2.js`로 분리했다
  - 공통 `tokens.css`의 폰트만 로컬 번들로 바꿨다(OFL 확인 후)
- 디자인 결정 근거:
  - 3초 판독을 위해 남은 시간을 가장 크게 표시
  - 권장 출발과 마지막 탑승을 라벨로 분리
  - 열차 위치는 시뮬레이션이라고 항상 표시
  - 연결되지 않은 기능(주소 검색, 위치 권한, PRIM)은 화면에 "연결되지 않음"이라고 명시
- 시뮬레이터:
  - 첫 부팅의 Data Migration 오류는 재부팅 후 재발하지 않았다. 홈 화면 표시를 확인했다
  - 로그의 402 오류는 Vision Pro 기기 정의에 관한 것이라 iPhone 부팅과 무관하다고 판단했다
- 검수: 자동 테스트가 실제 버그(`data-view` 속성 충돌로 버튼이 작동하지 않음)를 찾았다. 스크린샷 검수로 320px 배치 문제 4건을 찾아 수정했다
- 배운 AI 활용 기술:
  - 사용자의 수정 지시(작은 픽셀 글자)는 "규칙 + 자동 검사"로 바꾸면 회귀를 막을 수 있다
  - 같은 테스트를 오프라인으로 실행하면 "인터넷 없이 동작"을 증거로 남길 수 있다

### 2026-11-27 / TASK 005-B — 최종 디자인 승인 및 Day 1 마무리
- 사용자 지시:
  - 탑승 가능 판단의 여유를 권장 출발과 분리
  - `+1` 설명 추가, 하드웨어 EN의 "AV" 수정
  - 테스트 추가, push 전 비밀정보 검사를 규칙으로 만들기
  - Concept D Approved 처리, TASK 006 계획 작성(구현 금지)
- PO 피드백 반영:
  - TASK 005 보고에서 검사 결과를 확인하기 전에 push가 실행된 문제를 지적받았다
  - → `scripts/secret-scan.sh`를 만들고(종료 코드로 통과·실패 판단), CLAUDE.md에 "CLEAN일 때만, 결과 확인 후 다음 단계에서 push" 규칙을 적었다
  - 가짜 토큰을 심어 검사가 실제로 잡는지 대조 실험으로 확인했다
- 결정:
  - 탑승 여유 `CATCH_MARGIN = 2분`(권장 출발 `MARGIN = 5분`과 별개)
  - 배지 3단계(Attrapable / Juste / Trop tard). 기존 디자인은 유지
- 검수: 새 문구 때문에 생긴 390px 하단 탭 회귀를 스크린샷으로 발견했다 → 수정하고 회귀 테스트를 추가했다
- 산출물: DESIGN.md 최종 사양(Approved), TASK006_MACOS_MVP_PLAN.md
- 배운 AI 활용 기술:
  - "검사했다"는 말보다 종료 코드로 판단하는 검사 스크립트와 대조 실험이 더 믿을 만한 증거다
  - 작은 문구 추가도 레이아웃 회귀를 만들 수 있으므로 화면 고정 요소도 테스트로 지킨다

### 2026-11-27 / TASK 006 — macOS 네이티브 MVP 구현
- 사용자 지시: Concept D를 Swift, SwiftUI, Swift Package로 실행 가능한 macOS 앱으로 구현(Mock 데이터, 오프라인). 공통 데이터 계약과 막차 로직(#11, #12) 포함. 테스트, 스크린샷, GitHub 갱신, 검사 후 push. 다른 플랫폼은 시작하지 않음
- AI 도구/모델: Claude Code, Claude Opus 5.5
- 결정:
  - `shared/`에 데이터 계약, fixture 10종(기대 결과 포함), FR/EN 문구, 디자인 토큰을 두고 앱은 복사본을 번들한다. 복사본이 다르면 테스트가 실패한다
  - 화면 상태는 하나의 시나리오와 하나의 시계로만 계산한다(카운트다운과 Mochi가 어긋나지 않음)
  - 확인되지 않은 막차는 MISSED로 단정하지 않는다(`isLastOfService`)
  - Mochi는 HTML 프로토타입의 픽셀 데이터를 Swift로 옮기고, Node로 뽑은 원본 좌표와 칸 단위로 비교한다
  - 실제 창 증거는 앱이 자기 창을 저장하는 방식으로 남긴다(화면 기록 권한 불필요). 마우스 조작은 PO 검수로 남긴다
- 검수와 수정(AI가 스크린샷을 직접 보고 찾은 것 포함):
  - 픽셀 폰트 합자 때문에 "Vérifie"가 "VériFie"로 보임 → 합자 끄기 + 회귀 테스트 (TASK 004의 "fictives" 문제와 같은 종류)
  - 스위치와 배지 양옆의 각진 자국 → 모서리 방식 변경
  - 넓은 창에서 두 카드 높이가 다름 → 같은 높이
  - 테스트가 시간 경과 후 데이터를 "오래됨"으로 잘못 판단 → 계약에 체크포인트별 `fetchedAt` 추가
  - 색 비교 테스트가 색공간을 두 번 변환해 모두 실패 → 원래 값으로 비교
  - 동기화된 Desktop 폴더에서 폰트가 "이름 2.ttf"로 복제되어 commit됨 → 제거, 스크립트 수정, 검출 테스트 추가
- 결과: Swift 테스트 76개 통과, HTML 디자인 테스트 343개 유지, `.app` 실행과 창 11장 캡처, 재실행 후 설정 복원, 네트워크 소켓 없음
- 사용자 검수: 대기 중 (#13은 In Progress 유지)
- 배운 AI 활용 기술:
  - "실행했다"와 "사람이 조작했다"를 나누어 기록하면 검수자가 무엇을 직접 확인해야 하는지 분명해진다
  - 디자인 원본(HTML)의 데이터를 자동으로 뽑아 네이티브 구현과 비교하면 "비슷해 보인다"가 아니라 "같다"를 증명할 수 있다

### 2026-11-27 / TASK 007 — macOS 최종 승인, iOS 네이티브 MVP
- 사용자 지시:
  - macOS 검수 결과(8개 항목 통과)를 기록하고 #13을 종료
  - iOS 앱을 Swift, SwiftUI, 직접 작성한 Xcode 프로젝트로 구현(MetroPocketCore 재사용, Mock, 오프라인)
  - 시뮬레이터에서 실행하고 XCUITest 실행
  - 문서와 GitHub 갱신
- AI 도구/모델: Claude Code, Claude Opus 5.5. swift-lsp 플러그인을 확인했다. 파일 단위 심볼 분석은 동작했지만 파일 사이 참조 검색은 인덱스가 없어 결과가 없었다(구현에는 지장 없음)
- 결정:
  - 공통 패키지 위치(`apps/macos`)는 옮기지 않고 Xcode 프로젝트에서 로컬 패키지로 참조했다(코드 복제 없음)
  - `MetroPocketUI`를 CoreText 기반으로 바꿔 iOS에서도 빌드되게 했다. macOS 화면이 바이트 단위로 같은지 비교해 회귀가 없음을 확인했다
  - iOS에는 메뉴 막대가 없어서 설정 아래에 "Demo 도구" 카드를 두었다. Compact Mode는 iOS에 넣지 않았다
  - Xcode 16 형식(동기화 폴더)으로 프로젝트 파일을 짧게 유지했다. 생성 도구는 쓰지 않았다
- 검수와 수정:
  - 저장소가 iCloud 동기화 Desktop에 있어 코드 서명이 실패하는 원인을 찾았다 → 빌드 결과물을 Desktop 밖에 둔다
  - XCUITest가 "탭 막대 뒤의 버튼"을 눌러 상태가 바뀌지 않는 문제를 찾았다(테스트 코드 문제)
  - 시뮬레이터 스크린샷에서 다음 문제를 찾아 고쳤다:
    - 픽셀 폰트의 괄호가 중괄호처럼 보임
    - iPhone 화면에 "ce Mac"이라는 잘못된 문구
    - 키보드 위에 떠 있는 탭 막대
    - 잘린 주소 예시 문구
    - 큰 글자 크기에서 잘리는 시각
- 결과:
  - XCUITest 4개 통과
  - Swift 테스트 77개 통과(재설정 기능 테스트 1개 추가)
  - HTML 디자인 테스트 343개 유지
  - 네트워크 소켓 없음, 크래시 없음
- 사용자 검수: iOS 대기(#14 In Progress)
- 배운 AI 활용 기술:
  - 공통 코드를 바꿀 때 "이전 화면과 바이트 단위로 같은가"를 확인하면 다른 플랫폼 회귀를 빠르게 막을 수 있다
  - 자동 UI 테스트가 통과해도 스크린샷을 직접 봐야 문구 오류나 잘림을 찾을 수 있다

## TASK 008-A — Android 개발 환경 조사 (2026-11-30)
- 범위: 조사와 계획만 했다. 설치, 시스템 변경, 구현은 하지 않았다
- 확인한 것(이 Mac에서 직접 실행):
  - i5-1038NG7(10세대), RAM 16 GB, 여유 82 GiB, macOS 26.2
  - `kern.hv_support=1`
  - JDK, SDK, Android Studio 모두 없음
  - Homebrew `openjdk@17/21`에 bottle 없음
- 공식 문서:
  - Android Studio는 6세대 이상 Intel을 지원하지만 Intel Mac 지원을 "phasing out"한다고 밝힘
  - 에뮬레이터를 쓰려면 RAM 16 GB가 최소
  - AGP 9.5 / Gradle 9.6 / JDK 17 / Compose BOM 2026.11.01 / Kotlin 2.4.21
- 결정(제안): 명령줄 도구 중심의 최소 구성(관리자 권한 불필요)을 권장. 빌드 결과물은 iCloud Desktop 밖에 둔다
- 사용자 결정 대기: 설치 방법, JDK/SDK 설치, SDK 라이선스 동의

## TASK 007-B — iOS 최종 검수 (2026-11-30)
- PO 피드백: 설정에서 주소 입력 뒤 검색 버튼을 누를 수 없음
- 원인:
  - 버그가 아니라, 프로토타입대로 일부러 비활성화한 버튼이었다.
  - 하지만 iPhone에서는 조금 흐리게만 보여서 고장 난 버튼처럼 보였다.
  - 안내 문구도 다른 문장 끝에 붙어 있었고, iOS에는 툴팁이 없다.
- 수정:
  - "Recherche indisponible / Search unavailable" 라벨, 점선 모양
  - "직접 입력 후 저장" 안내를 따로 한 줄로 표시 (FR/EN)
- 추가 검증:
  - Demo 상황 8종을 확인하는 UI 테스트를 추가해 Demo 항목 14개(fixture 10종) 전체를 자동 확인
  - macOS 빌드 스크립트가 iCloud 때문에 가끔 서명에 실패하던 문제를 고침(임시 폴더에서 서명)
- 배운 점: "의도적으로 비활성화"만으로는 부족하다. 비활성 상태가 **그렇게 보이고, 이유와 대안이 바로 옆에 있어야** 사용자가 버그로 오해하지 않는다.

## TASK 007-C — "앱이 튕김" 조사 (2026-12-04/05)
- **원인:** 앱 크래시가 아니었다.
  - 테스트 스크립트가 시뮬레이터에 남긴 XCUITest 실행 도구(`MetroPocketiOSUITests-Runner`)가 홈 화면에 앱 옆에 있었다.
  - 아이콘도 앱과 똑같은 빈 아이콘이었다.
  - 이 도구를 열면 바로 홈 화면으로 돌아와서 앱이 튕기는 것처럼 보였다.
  - 근거: 시뮬레이터 로그. 실제 앱은 종료 기록과 크래시 보고서가 없었다.
- **수정:**
  - 테스트 후 실행 도구를 자동으로 삭제한다.
  - 테스트 스크립트가 실제 테스트 결과 코드를 돌려주게 했다.
  - 테스트 전 시뮬레이터 부팅을 기다린다.
  - 앱에 Mochi 아이콘을 넣었다.
  - iPhone 홈 화면 아이콘으로 재진입 5회와 재실행 5회를 하는 회귀 테스트를 추가했다.
- **사용자 데이터 보호:** 테스트는 iPhone 16e에서 돌렸다. 사용자가 저장한 주소가 있는 iPhone 17 Pro는 초기화하지 않았다.
- **배운 점:**
  - "튕김" 보고는 먼저 로그에서 **어떤 프로세스가** 종료됐는지 확인한다.
  - 테스트 도구가 사용자 환경에 남기는 흔적도 제품 품질의 일부다.

## TASK 008-B — Android 명령줄 개발 환경 (2026-12-05)
- 승인 범위 안에서만 설치: JDK 17, SDK cmdline-tools, Platform/Build/Platform Tools, Emulator, API 36 이미지 1개, AVD 1개, Gradle과 의존성
- 무결성: JDK·Gradle은 SHA-256, cmdline-tools는 Google 공식 목록의 SHA-1로 확인. SDK 패키지는 공식 도구가 직접 내려받음
- **예상 밖 1 — 라이선스:** cmdline-tools 24.0부터 `sdkmanager`가 새 Android CLI 래퍼가 되어 `--licenses`가 없어졌다. 공식 목록에서 라이선스 원문을 뽑아 보여 주고 사용자가 `yes`를 입력해야 설치하는 스크립트를 만들었고, 사용자가 직접 실행했다
- **예상 밖 2 — 사용 기록:** Android CLI는 기본으로 사용 기록을 보낸다. 옵션을 알기 전 첫 실행에서 4건이 대기열에 생겼다. 이후 모든 명령에 `--no-metrics`를 붙였고, 대기열이 늘지 않는 것을 확인했다
- **예상 밖 3 — compileSdk:** Compose 1.13.0이 compileSdk 37.1을 요구해 첫 빌드가 실패했다. `platforms;android-37.1`(64 MB)을 추가해 해결
- 결과: 에뮬레이터 93초 만에 부팅, adb 연결, 검증용 앱 빌드·설치·실행·화면 확인. 다운로드 약 2.6–2.7 GB, 디스크 약 7.0 GB
- 배운 점:
  - 도구가 "예전 명령"을 그대로 받아도 내부가 바뀌었을 수 있다. 라이선스·수집 같은 동의 단계는 실행 전에 도움말과 바이너리로 먼저 확인한다
  - 삭제 명령은 변수 없이 정확한 경로를 먼저 보여 주고 승인받는다(사용자가 변수 포함 `rm` 명령을 거부함)

## TASK 008-C — Android 네이티브 MVP (2026-12-08)
- 시작 전: 사용자가 승인한 analytics 대기열 5건을 변수·와일드카드 없이 정확한 전체 경로로 삭제, 이후 0건 확인. 이미 전송된 데이터의 삭제 여부는 확인할 수 없음
- 구조: `core`(순수 Kotlin, JVM 테스트) + `app`(Compose). Swift `MetroPocketCore`를 한 줄씩 옮기고 같은 `shared/` fixture로 테스트. JSON 파서는 직접 작성해 새 의존성을 추가하지 않음
- 공유 자산은 빌드 때 Gradle 작업이 `shared/`, `design/`에서 생성 → 저장소에 복사본 없음, APK 안 파일이 원본과 같은지 스크립트가 확인
- **예상 밖 1 — 첫 실행 크래시:** 애니메이션 프레임 계산에서 Int 넘침으로 음수 인덱스가 나와 앱이 바로 종료됨. 실제 실행 + logcat으로 발견, `floorMod`로 고치고 회귀 테스트 추가
- **예상 밖 2 — 키보드:** AVD에 하드웨어 키보드가 켜져 있어 화면 키보드가 나오지 않음. 검증 중에만 설정을 켜고, 끝나면 원래 값으로 돌아왔는지 스크립트가 확인
- **예상 밖 3 — 불안정 테스트:** 1/3 확률로 실패. 키보드가 열린 동안 탭을 숨기는 의도된 동작 때문 → 테스트가 사용자처럼 키보드를 닫도록 수정, 5회 반복 통과
- iOS 교훈 적용: 결과 문구가 아니라 각 도구의 종료 코드와 JUnit XML 개수로 판정, 스크립트 자체 버그(XML 루트 이름, `minSdkVersion` 이름)도 실패로 드러나게 함
- 다운로드: TASK 008-C 전체 약 90 MB (Compose·UI 테스트 라이브러리 등, en0 수신량 측정값)

