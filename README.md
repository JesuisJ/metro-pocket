# Métro Pocket

> 🚧 **개발 초기 단계입니다.** 이 저장소에는 현재 기획 문서와 조사 결과만 있습니다. 앱 코드는 아직 작성되지 않았습니다.

## 프로젝트 소개

Métro Pocket은 파리와 일드프랑스(Île-de-France)의 실제 교통 데이터를 이용해 **집에 갈 수 있는 마지막 교통편**과 **권장 출발 시각**을 알려주는 레트로 LCD 픽셀 동반자 앱입니다. 작은 픽셀 몬스터(가칭 *Mochi*)가 남은 시간에 따라 표정과 행동을 바꿉니다.

*Métro Pocket est un compagnon pixel rétro (écran LCD vert) qui indique le dernier trajet pour rentrer chez soi et l'heure de départ conseillée, à partir des données réelles d'Île-de-France Mobilités.*

## 제작 목적 및 배경

- **AI 활용 실험 프로젝트입니다.** Product Owner(사용자)는 코드를 직접 작성하지 않습니다. 기획, 디자인, 개발, 테스트, 문서화, 프로젝트 관리를 모두 AI에게 맡기고, 사용자는 제품 결정, 결과 검수, 권한 승인만 담당합니다.
- 주된 목표는 AI에게 업무를 맡기고, 결과를 검수하고, 반복해서 개선하는 능력을 기르는 것입니다.
- 아이디어는 스마트 교통 키링 레퍼런스에서 출발했습니다. 여기에 "막차", "실시간 교통", "귀가 도우미"를 합쳤습니다.

## 주요 기능

모든 기능이 **개발 예정**입니다. 실제로 구현하고 검증한 기능은 아직 없습니다.

| 기능 | 우선순위 | 상태 |
|---|---|---|
| 집 주소 검색 및 기기 내 저장, 현재 위치 또는 수동 출발지 | P0 | 개발 예정 |
| 마지막 귀가 가능 경로, 다음 교통편 탐색 | P0 | 개발 예정 |
| 권장 출발 시각, 남은 시간, 몬스터 상태 변화 | P0 | 개발 예정 |
| 실제 데이터 연결, 명시적인 DEMO 모드 | P0 | 개발 예정 |
| 3개 화면: 초기 설정, 메인, 경로 상세 | P0 | 개발 예정 (디자인 확정) |
| 프랑스어 / 영어 전환 | P0 | 개발 예정 |
| 캐릭터 반복 애니메이션, 대체 경로 | P1 | 개발 예정 |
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
├── apps/                     # 플랫폼별 네이티브 앱 (예정)
│   ├── macos/  ios/  android/  linux/  windows/
├── shared/                   # 공통 자산과 명세 (예정, UI 코드는 공유하지 않음)
│   ├── assets/  design-tokens/  translations/  api-contracts/  test-fixtures/
├── design/                   # 디자인 시안 HTML 프로토타입, 스크린샷, 검수 문서 (작성됨)
├── docs/                     # 기획 및 기록 문서 (작성됨)
│   ├── PRD.md  DESIGN.md  ARCHITECTURE.md  ROADMAP.md
│   ├── AI_WORKFLOW.md  TEST_REPORT.md  API_RESEARCH.md
├── CLAUDE.md                 # Claude Code 작업 지침
├── .env.example              # 환경 변수 예시 (키 값 없음)
└── LICENSE
```

현재는 `design/`, `docs/`, `CLAUDE.md`, `.env.example`, `LICENSE`만 있습니다.

## 개발 진행 상황

| OS | 구현 | 빌드 | 실행 | 실제 API |
|---|---|---|---|---|
| macOS | 미착수 | 미검증 | 미검증 | 미검증 |
| iOS | 미착수 | 미검증 | 미검증 | 미검증 |
| Android | 미착수 | 미검증 | 미검증 | 미검증 |
| Linux | 미착수 | 미검증 | 미검증 | 미검증 |
| Windows | 미착수 | 미검증 | 미검증 | 미검증 |

완료한 준비 작업:
- 기획 문서
- 개발 환경 조사
- Swift Command Line Tools로 SwiftUI 빌드 가능 여부 시험 (앱 코드 아님)
- GitHub 저장소 공개, Issues 및 라벨 구성
- Xcode 26.2 연결, iOS 26.3.1 시뮬레이터 런타임 설치 및 홈 화면 부팅 확인
- GitHub Project 보드: [Métro Pocket Development](https://github.com/users/JesuisJ/projects/1)
- 디자인 시안 A·B·C와 최종안 D HTML 프로토타입 (자동 테스트 343개 통과, 네트워크 차단 상태에서 실행, **Approved**)
- push 전 비밀정보 자동 검사 스크립트 (`scripts/secret-scan.sh`)
- 다음 단계: macOS 네이티브 MVP (Swift, SwiftUI, Mock 데이터) — 계획: [docs/TASK006_MACOS_MVP_PLAN.md](docs/TASK006_MACOS_MVP_PLAN.md)
- 교통 API 문서 조사 (실제 요청은 아직 안 함)

자세한 일정과 검증 증거: [docs/ROADMAP.md](docs/ROADMAP.md), [docs/TEST_REPORT.md](docs/TEST_REPORT.md)

## 설치 및 실행 방법

> 아직 실행할 수 있는 앱이 없습니다. 플랫폼별 빌드 및 실행 방법은 구현 후 이 섹션에 추가할 예정입니다.

환경 변수 준비 (예정):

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

픽셀 폰트 Pixelify Sans, Press Start 2P는 각 저작자의 SIL Open Font License 1.1을 따릅니다. 라이선스 파일은 [design/assets/fonts/](design/assets/fonts/)에 함께 들어 있습니다.
