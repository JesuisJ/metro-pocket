# Métro Pocket — Roadmap

1차 컨펌: 2026-11-29 15:00–16:00 (Europe/Paris).
아래 시간은 임시 계획이며 실제 일정 충돌과 이동 시간은 미확인. 총 11시간 예상.

## 11/26 목 20:00–22:00 — 기획 (2h)
- [x] 레퍼런스, 제품 콘셉트, MVP, 사용자 시나리오
- [x] 디자인 방향 및 3안 위임
- [x] 기술 후보와 문서 초안
- [x] Claude Code 환경 검사 및 첫 업무 지시 준비 (TASK 001, 결과는 AI_WORKFLOW 참고)

## 11/27 금 09:00–13:00 — 첫 구현 (4h)
- [x] 환경 검사, Git 저장소 초기화, gh 설치, 첫 로컬 commit (TASK 002)
- [x] GitHub 로그인 (사용자), noreply 작성자, MIT 라이선스, 공개 저장소 생성/첫 push (TASK 003)
- [x] Xcode 26.2 설치 (사용자, ~/Downloads 위치)
- [x] Xcode를 /Applications로 이동, `xcode-select` 전환 (사용자, TASK 003-B에서 검증)
- [x] iOS 26.3.1 Universal 시뮬레이터 런타임 설치 (9.7 GB)
- [x] 시뮬레이터 부팅 검증 (#7): 재부팅 후 홈 화면 표시와 Simulator.app 실행 확인 (TASK 005)
- [x] GitHub Issues 및 라벨 생성 (TASK 003-B)
- [x] GitHub Project "Métro Pocket Development" 생성, Issue 24개 연결 (TASK 005)
- [x] 공식 API 조사 (docs/API_RESEARCH.md, TASK 003)
- [ ] ⛔ PRIM 키 발급 (#21, Blocked: PRIM 사이트가 계속 새로고침됨, 나중에 진행)
- [ ] ⛔ 첫 실제 API 요청 검증 (#22, Blocked)
- [x] Mock 데이터 공급자 분리 설계 (#9, ARCHITECTURE.md). 구현은 플랫폼별 작업에서 진행
- [x] 디자인 3안 HTML 프로토타입 제작 및 검수 (#8, TASK 004, design/index.html)
- [x] 디자인 방향 선택: Concept D — Retro Pocket (#10, PO)
- [x] Concept D 프로토타입 제작 및 검수 (#24, 329 tests pass)
- [x] Concept D 최종 보완 및 **Approved** (2026-11-27, TASK 005-B, 343 tests pass)
- [x] push 전 비밀정보 검사 스크립트 및 CLAUDE.md 규칙
- [x] TASK 006 macOS MVP 계획 (docs/TASK006_MACOS_MVP_PLAN.md)
- [x] 공통 데이터 계약과 DEMO fixture 10종 (#11, TASK 006)
- [x] 막차 계산 로직과 경계값 테스트 (#12, TASK 006)
- [x] TASK 006: macOS 네이티브 MVP 구현, `.app` 빌드, 실행 검증 (#13, Swift 테스트 76개 통과)
- [x] macOS MVP 사용자 검수 8개 항목 통과, 최종 승인 (#13 Done, TASK 007)
- [x] TASK 007: iOS 네이티브 앱 구현, 시뮬레이터 실행, XCUITest 4개 통과 (#14)
- [x] iOS DEMO MVP 사용자 검수 10개 항목 통과, 최종 승인 (#14 Done, 2026-12-05). 실제 iPhone·PRIM·GPS·주소 검색은 미검증/미구현
- [x] TASK 008-A: Android 개발 환경 조사와 구현 계획 (docs/TASK008_ANDROID_PLAN.md, #15)
- [x] TASK 008-B: Android 명령줄 개발 환경 설치, 에뮬레이터 부팅, 최소 Compose 앱 빌드·설치·실행 검증 (#15, docs/ANDROID_ENV.md)
- [x] TASK 008-C~E: Android DEMO MVP 구현, 사용자 최종 승인 (#16 Done, 2026-12-09). 실제 기기·TalkBack·PRIM·GPS·주소 검색 미검증/미구현
- [x] TASK 009-B: Linux 개발 환경 (Docker + Ubuntu 24.04 + VNC 5902, GitHub Actions) — 조건부 승인 2026-12-10 (#17 Done, VNC의 ô·복사/붙여넣기는 미해결로 기록)
- [x] TASK 009-C/D: Linux 네이티브 MVP (C11 + GTK4) — 자동 검증 94개, 사용자 검수 12/12, 최종 승인 (#25 Done, 2026-12-10). 실제 Linux PC·Wayland·GPU·HiDPI·Orca 미검증, PRIM·GPS·주소 검색·Compact Mode·패키징 미구현. [LINUX_MVP.md](LINUX_MVP.md)
- [x] TASK 010-A: Windows 개발 환경 조사와 MVP 계획 (#18, [TASK010_WINDOWS_PLAN.md](TASK010_WINDOWS_PLAN.md))
- [x] TASK 010-B: Windows CI 환경 검증(최소 WinUI 3 창, GUI 자동화 43/43, 스크린샷) + C# 공통 로직 77개 테스트 (#18, [WINDOWS_ENV.md](WINDOWS_ENV.md))
- [x] TASK 010-C: Windows 네이티브 MVP (C# + WinUI 3) — 구현 완료, GUI 자동 검사 200개 × 3회 연속 통과(run 48689572339). 자동 검증으로 승인(2026-12-12, #18 Done). 실제 PC 검수는 #26. 실제 Windows PC·HiDPI·IME·Narrator 미검증, PRIM·GPS·주소 검색·Compact Mode·코드 서명 미구현. [WINDOWS_MVP.md](WINDOWS_MVP.md)
- [x] TASK 010-C 자동 검증 결과 승인 (2026-12-12). 실제 Windows PC 사용자 검수는 아직 승인 전
- [x] TASK 010-D: Windows 사용자 검수 준비 — 검수 HTML 페이지(`docs/review/windows/index.html`), ZIP 다운로드·SHA-256·재생성 안내 완료. 당시 사용자 검수 결과 대기(#18 In Progress). 이후 TASK 010-E 자동 검증 승인으로 #18 Done, 실제 PC 검수는 #26으로 분리. [WINDOWS_REVIEW.md](WINDOWS_REVIEW.md)
- [x] TASK 010-E: Windows AI 기반 최종 검증 — GUI 204/204 × 3(run 48923870587, 복사·붙여넣기 추가), 항목별 상태표 [WINDOWS_VERIFICATION.md](WINDOWS_VERIFICATION.md). 실제 Windows PC 검수 미실행, 사용자 시각 검수 대기(후속 항목)
- [x] TASK 011-A: 5개 플랫폼 통합 품질 조사 — P0·P1 0건, P2 6건, P3 7건, 미구현 1건 [TASK011_QUALITY_AUDIT.md](TASK011_QUALITY_AUDIT.md)
- [x] TASK 011-B: 4개 Core sweep 독립 기준 비교, 접근성 이름 검사(iOS·Android·Windows), 번역·리소스 검사, Windows 설정 ACL, Linux 클립보드
- [x] TASK 011-C: macOS·iOS·Android·공통 리소스 CI 추가, 5개 workflow 모두 성공 (#19 Done)
- [x] TASK 011-D: README·ARCHITECTURE·플랫폼 문서 통합
- [x] TASK 012-A: PRIM 접근 문제 조사 — 사이트 쪽 새로고침 반복 재현, 토큰 절차·쿼터·지원 연락처 정리, 문의 초안(미발송) [PRIM_ACCESS.md](PRIM_ACCESS.md)
- [x] TASK 012-B: 실제 데이터 연동 설계 — 기능별 API, 아키텍처(공급자 인터페이스 + 사용자 본인 토큰), 오류·캐시·보안, 검증 계획 [REALTIME_DATA_DESIGN.md](REALTIME_DATA_DESIGN.md)
- [ ] ⛔ TASK 012-C: PRIM 첫 실제 요청과 공통 변환 — PRIM 응답을 공통 스키마(`shared/api-contracts`)로 바꾸고 첫 요청을 검증한다(#22). 토큰(#21)과 사용자 승인 필요. 보류
- [ ] ⛔ TASK 012-D: 5개 플랫폼 PRIM 공급자 구현 — 012-C 이후 각 앱의 PRIM stub을 실제 공급자로 바꾸고 출처 표기(#23)를 적용한다. 보류
- [x] TASK 011-E: 테스트 안정성(#28) — Linux 클릭 유실 원인 확인·수정, Android 입력 준비 확인, C·C# sweep 음성 검사, Linux 접근성 이름 자동 검사, 비밀정보 검사 강화와 자체 검사·CI
- [x] TASK 014-A: GitHub 포트폴리오 — README 보강(문제, 공통 규칙, 플랫폼별 구조, 개인정보, 향후 계획), 영어·프랑스어 소개 문서 (#29)
- [x] TASK 014-B: 통합 시연 페이지 `docs/demo/index.html` — 실제 앱 스크린샷, FR/EN, 플랫폼 전환, 확대 보기, 오프라인, 자동 검사 40개 (#30)
- [x] TASK 014-C: AI 활용 개발 Case Study, 취업용 소개 문구 초안 (#31)
- [x] TASK 014-D: 시연 페이지 GitHub Pages 공개 — <https://jesuisj.github.io/metro-pocket/> (allow-list 배포, 공개 URL 검사 41/41) (#32)
- [x] TASK 014-D-2: 시연 페이지 UI/UX 개선(한국어, GitHub 링크, 모바일 비교표, Mochi·Concept D 정렬, Mochi Linux 추가) — 공개 URL 자동 검사 76/76. **사용자 최종 검수 3/3 PASS, 최종 디자인과 FR/EN/KO 승인** (#33)
- [x] FINAL PROJECT AUDIT(2026-12-13): P0·P1 0건, 문서 정리(P2-1) 후 종료 권고. 결과는 FINAL CLOSEOUT 기록 참고
- [ ] TASK 013 · TASK 014-E: **내용 미정의.** 저장소와 작업 기록에 이름만 있고 정의가 없음(FINAL PROJECT AUDIT 확인). 사용자가 내용을 정할 때까지 보류
- [x] iOS 구현 및 시뮬레이터 빌드/실행 (TASK 007)
- [x] Git commit, 승인된 공개 push (TASK 003부터. 모든 push 전 `sh scripts/secret-scan.sh` CLEAN 확인)

## 11/28 토 19:00–22:00 — 확장 (3h)
일정은 계획보다 늦어졌고, 아래 항목은 2026-12-08~12에 끝냈다.
- [x] Android, Linux, Windows 네이티브 구현 (TASK 008·009·010, #16·#25·#18 Done)
- [x] GitHub Actions 플랫폼별 빌드 구성 (`shared`·`apple`·`android`·`linux`·`windows`, TASK 009-B·010·011-C, #19 Done)
- [x] 공통 fixture 테스트, 디자인 일관성, 오류 수정 (TASK 011-A~E, 독립 기준 sweep 1,359줄). Linux·Windows 디자인 차이 Q-03~05는 미결정
- [x] 가능한 실제 실행 검증 및 증거 기록 (TEST_REPORT). 실제 기기는 macOS만, 나머지는 시뮬레이터·에뮬레이터·Docker·Windows CI

## 11/29 일 12:00–14:00 — 검수 (2h)
- [x] 실제 API/DEMO 구분 및 5개 플랫폼 상태 점검 (TASK 011-A, FINAL PROJECT AUDIT). 실제 API는 미연결
- [x] README, 실행 방법, 스크린샷, TEST_REPORT (TASK 011-D·014-A). 시연 영상은 만들지 않았고 공개 시연 페이지로 대신함
- [x] 비밀/개인정보/라이선스 검사 및 공개 상태 확인 (`secret-scan.sh`와 `secrets` CI, Pages allow-list)
- [x] AI 활용 사례, 미완성 기능, 후속 계획 정리 (AI_CASE_STUDY, PROJECT_OVERVIEW, README 한계와 향후 계획)

## 완료 기준
최종 목표: 5개 네이티브 앱 모두 실제 실행 검증. 1차 컨펌 최소 목표(추천안): macOS 작동 프로토타입, 기획 문서, 공개 저장소, AI 작업 기록 및 나머지 플랫폼의 정확한 진행 상태. 최소 목표는 최종 숙제 조건을 대체하지 않는다.
실제 API 실패 시 데모 시연은 가능하나 실제 데이터 기능은 미완료로 표시.
시간 부족 시 추가 기능보다 핵심 UI, 검증 가능한 구현, 문서화 우선.

현재 상태 (2026-12-15, TASK 015 기준. 실제 API와 정식 배포는 미완료):

| OS | 구현 | 빌드 | 실행·자동 검사 | CI | 사용자 검수 | 실제 API |
|---|---|---|---|---|---|---|
| macOS | 구현 (DEMO) | `.app` 빌드 검증 | 실제 Mac 실행, `swift test` 79개 | `apple.yml` | 승인 | 미연결 |
| iOS | 구현 (DEMO) | 시뮬레이터 빌드 검증 | 시뮬레이터 XCUITest 7개 | `apple.yml` | 승인 (실기기 미검증) | 미연결 |
| Android | 구현 (DEMO) | 디버그 APK 빌드 검증 | core 66개, 에뮬레이터 UI 테스트 9개·실행 검사(CI 39, 로컬 40) | `ci.yml` → `android.yml`: APK 검사 + KVM 에뮬레이터 UI·실행 검사 | 승인 (실기기 미검증) | 미연결 |
| Linux | 구현 (DEMO) | Docker(Ubuntu 24.04) 빌드 검증 | 앱 검사 109개(로컬·CI headless), ctest 56개 × 3개 시간대 | `ci.yml` → `linux.yml` | 승인 (실제 PC 미검증) | 미연결 |
| Windows | 구현 (DEMO) | CI에서 x64 빌드·ZIP 검증 | CI runner GUI 검사 215개 × 3회, 공통 로직 78개 | `windows.yml` | AI 기반 자동 검증 승인. 실제 PC 검수는 PC가 없어 보류(#26) | 미연결 |

## 향후
앱 데이터 계약 안정화 → 마이크로컨트롤러/OLED 또는 LCD → 통신 프로토콜 → 배터리/버튼 → 3D 프린팅 케이스. 이번에는 하드웨어 구매/구현 없음.

## 2026-12-08 — TASK 008-C: Android 네이티브 MVP (Issue #16, 사용자 검수 대기)
- 완료: Kotlin + Jetpack Compose 앱 `apps/android` (`core` 로직 모듈 + `app` UI 모듈), 3개 화면, Mochi 6개 상태, DEMO 시나리오 14개, FR/EN, 주소·출발역·언어 저장
- 검증: `sh scripts/test-android.sh` 33개 항목 통과(종료 코드 0), macOS `swift test` 78개 통과, macOS·iOS 빌드 확인
- 다음: 사용자 검수 → 승인 시 #16 Done. 이후 Linux(TASK 009) 착수 여부는 사용자 결정

## 2026-12-08 — TASK 008-D: Android 실행 스크립트 수정, 미확인 4개 항목 검증
- `sh scripts/android-app.sh run`이 에뮬레이터가 꺼져 있어도 동작하도록 수정, 주소 저장·완전 종료 후 재실행·검색 안내·키보드/뒤로 가기 확인
- `sh scripts/test-android.sh` 38개 항목 통과. #16은 사용자 최종 승인 대기(In Progress)

## 2026-12-09 — TASK 008-E: Android 키보드 입력 수정
- 화면 키보드(프랑스어 AZERTY + 영어) 사용 가능, 악센트 입력·저장·재실행 확인, 전체 검증 39개 통과. #16 사용자 최종 승인 대기

## 2026-12-09 — TASK 009-A: Linux 개발 환경 조사 (구현 전)
- 조사·계획만 완료: [TASK009_LINUX_PLAN.md](TASK009_LINUX_PLAN.md). 추천: Docker + Xvfb/VNC(주) + GitHub Actions(재현). 설치·다운로드는 사용자 승인 후 TASK 009-B

## 2026-12-09 — Android DEMO MVP 사용자 최종 승인
- 사용자가 키보드 입력을 직접 검수하고 Android DEMO MVP를 승인. Issue #16 Done
- 그대로 남은 항목: 실제 Android 기기, 다른 화면 크기, TalkBack 실사용, 출시용 서명, 실제 교통 데이터(PRIM 보류), Mac 물리 키보드 + 한글 입력 소스 조합(자동 재현 불가)
- 다음: Linux — TASK 009-A 조사 완료, TASK 009-B(설치·구현)는 사용자 승인 대기

## 2026-12-10 — TASK 009-B: Linux 개발 환경 구축
- Docker Desktop 4.63.0 + Ubuntu 24.04.5(x86_64) 이미지: GTK 4.14.5, GLib 2.80.0, json-glib 1.8.0, gcc 13.3, CMake 3.28, Valgrind 3.22, Xvfb + x11vnc
- 최소 GTK4 검증 앱(MVP 아님): `sh scripts/linux-env.sh run` → 화면 공유 앱으로 `vnc://localhost:5901`
- `sh scripts/test-linux.sh` 34/34 통과(빌드, ctest, ASan/UBSan, Valgrind, xdotool·VNC 클릭/악센트 입력, 종료/재실행, 보안 설정)
- GitHub Actions `linux` 워크플로 추가 (결과는 TEST_REPORT)
- 다음: 사용자 VNC 검수 → 승인 시 TASK 009-C(Linux MVP) 착수 여부 결정

## 2026-12-10 — TASK 009-C: Linux 네이티브 MVP (Issue #25)
- 완료: C11 + GTK 4 + json-glib 앱 `apps/linux` (`core` 로직 + `app` 화면), 홈·경로·설정 3개 화면, Mochi 6상태, DEMO 시나리오 14개, FR/EN, 주소·출발역·언어 저장, 좁은/보통/넓은 창 배치
- 검증: `sh scripts/test-linux-app.sh` 94/94 연속 3회, 환경 회귀 46/46, macOS 78개·iOS 빌드·Android core 65개 회귀 통과
- 다음: 사용자 VNC 검수 → 승인 시 #25 Done. TASK 009-D·TASK 010·Windows는 사용자 지시 전까지 시작하지 않음

## 2026-12-10 — TASK 009-D: Linux 최종 승인
- 사용자 VNC 검수 12/12 PASS, 추가 피드백 없음 → Linux DEMO MVP 최종 승인, #25 Done
- 009-B의 VNC 입력 문제(ô, 복사·붙여넣기)는 이번 검수 항목 "프랑스어 악센트 입력 및 복사·붙여넣기" PASS로 기록 (문자별·방향별 전체 검증으로 보지 않음)
- 설정 유지: 앱 재실행 시 유지(검증), 컨테이너 종료 후에는 설계상 유지하지 않음

## 2026-12-10 — TASK 010-A: Windows 개발 환경 조사 (Issue #18)
- 현재 Mac(Intel i5-1038NG7, 16 GB, macOS 26.2, 남은 디스크 69 GB) 재확인, 개발 방식 A~E 비교, 추천안과 010-B 이후 계획: [TASK010_WINDOWS_PLAN.md](TASK010_WINDOWS_PLAN.md)
- 설치·다운로드·구현 없음. 다음: 사용자 승인 후 TASK 010-B

## 2026-12-10 — TASK 010-B: Windows 개발 환경 검증과 공통 로직 (Issue #18)
- GitHub Actions 표준 무료 runner(windows-2025)에서 WinUI 3(Windows App SDK 2.7.2, .NET 10) 빌드 → ZIP → 실행 → 실제 마우스·키보드 입력 → 스크린샷 → Artifact까지 검증. 최종 run 48666599149
- C# 공통 로직 77개 테스트: Windows·Ubuntu(3개 시간대)·macOS(4개 시간대)에서 통과, 시간 계산 sweep 해시 일치
- 다음: 사용자 승인 후 TASK 010-C(Windows MVP UI 3개 화면). 사용자 최종 검수에는 실제 Windows PC 또는 VM 필요(별도 승인)

## 2026-12-11 — TASK 010-C: Windows 네이티브 MVP (Issue #18)
- 3개 화면, Mochi 6상태 애니메이션, DEMO 시나리오 14개, FR/EN·주소·출발역 저장과 복원, 3단계 창 레이아웃, 키보드 단축키, 앱 아이콘: [WINDOWS_MVP.md](WINDOWS_MVP.md)
- GitHub Actions에서 실제 WinUI 앱 GUI 검사 200개를 3회 연속 통과(run 48689572339). 공통 로직 77개 유지, 기존 4개 플랫폼 회귀 통과
- 다음: 사용자 최종 검수(실제 Windows PC 또는 VM, 별도 승인). VM 설치·전체 플랫폼 마무리 TASK는 사용자 승인 전까지 시작하지 않음

## 2026-12-12 — TASK 010-D: Windows 사용자 검수 준비 (Issue #18)
- TASK 010-C 자동 검증 결과 승인(GUI 200/200 × 6회, 공통 로직 77/77, 4개 플랫폼 회귀, main run 48691726706)
- main run의 실제 Windows 스크린샷 26장과 Concept D 기준 이미지 6장으로 검수 페이지 `docs/review/windows/index.html`을 만들었다. 체크리스트, 피드백 입력, 결과 복사 기능 포함
- 실행 ZIP 다운로드, 전체 SHA-256, 만료일(2026-12-25), SmartScreen 주의, Artifact 재생성 방법: [WINDOWS_REVIEW.md](WINDOWS_REVIEW.md)
- 앱 코드와 CI는 바꾸지 않았고 CI를 다시 실행하지 않았다
- 다음: 사용자 검수 결과 수신. 그 전에는 TASK 010-E와 TASK 011을 시작하지 않는다

## 2026-12-12 — TASK 010-E · 011-A (Issue #18)
- PO 결정: 실제 Windows PC가 없어 AI 기반 자동 검증을 진행 기준으로 사용한다. 실제 PC 검수와 시각 검수는 후속 항목이다
- 010-E: 복사·붙여넣기 검사를 추가해 GUI 204/204 × 3 통과(run 48923870587). 항목별 상태: [WINDOWS_VERIFICATION.md](WINDOWS_VERIFICATION.md)
- 011-A: 5개 플랫폼 비교와 문제 14개: [TASK011_QUALITY_AUDIT.md](TASK011_QUALITY_AUDIT.md)
- 다음: TASK 011-B는 사용자 승인 후 시작한다

## 2026-12-12 — TASK 011-B · 011-C · 011-D
- **011-B:** 4개 Core가 독립 기준 sweep(1,359줄)과 일치한다. iOS·Android·Windows에 접근성 이름 검사를 넣었다. 그 밖에 번역·리소스 검사, Windows 기본 설정 ACL, Linux 클립보드 검사를 더했다
- **011-C:** `shared`·`apple`·`android` workflow를 추가하고 `linux` Action을 SHA로 고정했다. 5개 workflow 모두 성공했다
- **011-D:** README와 설계 문서를 현재 수치에 맞췄다
- **다음:** 사용자 시각 검수(#26), PRIM 키(#21). TASK 012는 지시 후 시작한다

## 2026-12-12 — TASK 012-A · 012-B
- **012-A:**
  - PRIM 페이지가 로그인 없이도 몇 초마다 다시 불러와지는 현상을 재현했다. 매번 React #418 오류와 HTTP 405가 난다.
  - 사용자 쪽 설정으로 해결되는 문제가 아닐 가능성이 높다. 공식 문의 초안(FR/KR)을 만들었고, 발송은 사용자가 결정한다.
- **012-B:**
  - 공급자 인터페이스 + 앱별 직접 연결 + 사용자 본인 토큰을 권장한다(비용 0원, 서버 없음).
  - 공통 백엔드는 정식 배포 때 다시 판단한다.
- **다음:** 토큰 발급(#21) 후 TASK 012-C(사용자 승인 필요)

## 2026-12-12 — TASK 014-A · 014-B · 014-C (PRIM 연동보다 먼저 진행)
- **먼저 진행한 이유(PO 결정):** PRIM 키 발급(#21)과 문의 발송 여부가 아직 확인되지 않아 TASK 012-C·012-D를 계속 보류한다. API와 상관없이 할 수 있는 포트폴리오·시연·Case Study를 먼저 끝낸다. 정식 배포 완료를 뜻하지 않는다.
- **014-A:** README에 해결하려는 문제, 공통 데이터와 계산 규칙, 플랫폼별 구조, 개인정보 보호, 향후 계획, 포트폴리오 링크를 더했다. 영어·프랑스어 소개 문서: [PROJECT_OVERVIEW.en.md](portfolio/PROJECT_OVERVIEW.en.md), [PROJECT_OVERVIEW.fr.md](portfolio/PROJECT_OVERVIEW.fr.md)
- **014-B:** [docs/demo/index.html](demo/index.html) — 실제 앱 스크린샷만 사용하는 정적 시연 페이지. 외부 라이브러리·CDN·네트워크 요청이 없다. `sh scripts/test-demo-page.sh` 40/40. GitHub Pages는 켜지 않았다(별도 승인)
- **014-C:** [AI_CASE_STUDY.md](portfolio/AI_CASE_STUDY.md). 취업용 문구 초안(`CAREER_KIT.md`)은 개인 자료라 공개 저장소에 올리지 않고 로컬에만 두었다(공개 여부는 사용자 결정)
- **다음:** TASK 012-C(토큰·약관 확인 후 승인), TASK 013, TASK 014-D는 별도 승인 전까지 시작하지 않는다

## 2026-12-12 — TASK 014-D: 시연 페이지 GitHub Pages 공개 (Issue #32)
- **공개 URL:** <https://jesuisj.github.io/metro-pocket/> (무료 GitHub Pages, 로그인 없이 접속, HTTPS 강제)
- **배포 방식:** 저장소 전체가 아니라 `scripts/build-pages.py`가 만든 allow-list 사이트(페이지 1개 + 스크린샷·폰트·폰트 라이선스 66개, 67개 파일)만 `pages.yml`이 공식 Pages Actions로 올린다. main에서 시연 페이지·스크린샷이 바뀔 때만 실행된다.
- **비공개 유지:** `CAREER_KIT.md`는 로컬에만 있고 Git 추적·배포 대상이 아니다. 공개 URL에서 404를 확인했다.
- **다음:** TASK 012-C·012-D(PRIM), TASK 013, TASK 014-E는 계속 보류한다.

## 2026-12-13 — TASK 014-D-2: 공개 시연 페이지 UI/UX 개선 (Issue #33)
- **배경:** PO 검수(Mac·휴대폰) 기존 기능 PASS 26/28, FAIL 0. 피드백: 한국어 추가, GitHub 링크를 찾기 어려움, 모바일 비교표 글자가 세로로 줄바꿈, Mochi·Concept D 이미지 정렬이 어긋남.
- **반영:** FR/EN/KO 전환(한국어는 시연 페이지에만), 헤더·첫 화면·문서 목록의 GitHub 링크, 모바일 비교표·테스트 표 카드형, 모든 스크린샷 고정 틀(늘이거나 자르지 않음), Concept D 대표 이미지 우선, Mochi 6개 버튼·고정 높이 LCD·4개 같은 틀, 새 그림 로딩 중 이전 그림 흐리게.
- **상태:** 구현·자동 검증(70개)·공개 배포·공개 URL 재검증 완료. **PO 최종 디자인 승인은 아직이다.**
- **다음:** PO 재검수. TASK 012-C·012-D·013·014-E는 계속 보류.

## 2026-12-13 — TASK 014-D-2 추가 수정: Mochi 섹션 Linux 누락 (Issue #33)
- **PO 검수:** 디자인, 한국어, GitHub 링크, Comparaison, Mochi, Concept D 배치 모두 만족. Mochi 섹션에서 Linux만 빠져 있었다.
- **수정:** 실제 Linux 앱의 6개 상태 LCD 화면을 추가해 5개 플랫폼을 모두 보여 준다. 플랫폼이 빠지면 실패하는 자동 검사를 추가했다.
- **상태:** 구현·자동 검증(76개)·공개 배포 완료. **PO 최종 승인 대기.**

## 2026-12-15 — FINAL CLOSEOUT: DEMO 버전 개발 일시 종료
- **사용자 최종 승인:**
  - 공개 시연 페이지 3/3 PASS, 최종 디자인과 FR/EN/KO 승인(#33 Closed·Done)
  - FINAL PROJECT AUDIT 권고(문서 정리 후 종료)를 반영
- **정리한 것:** 문서 8개 정정(`5bbcb76`), #26 Windows 실제 PC 검수 보류(Blocked), Dependabot alerts 켜기(경고 0건, Android Gradle 의존성은 감시 범위 밖)
- **클라우드 인계:** 클라우드 커밋 `2fef9c4`는 복구하지 못했다. 같은 범위의 수정을 감사 결과로 다시 작성했다.
- **보류:**
  - PRIM 키 발급(#21) → 출처 표기(#23) → TASK 012-C(#22) → TASK 012-D
  - TASK 013·014-E(내용 미정의)
  - 정식 배포
  - ~~시연 페이지 Android "CI 9/9" 표기 정정~~ → TASK 015-G 클라우드 주기에서 처리
- **상태:** 추가 TASK 없이 대기

## 2026-12-15 — TASK 015: Mac 없이 동작하는 CI/CD (Issue #34~#40)
- [x] 015-B 클라우드 비밀정보 검사 오탐 수정 + 우회 방지(#34, PR #41)
- [x] 015-C Android 에뮬레이터 CI: UI 9/9 + 실행 검사 39/39, 연속 3회, 의도적 실패 검출(#35, PR #44)
- [x] 015-D Linux 109개 CI, 시연 페이지 76개 CI, Pages 경로·트리거, Android 의존성 제출(#36, PR #42·#43)
- [x] 015-E 하나의 필수 검사 `quality gate` + main ruleset(직접 push·실패 PR 병합 차단 확인)(#37, PR #45)
- [x] 015-F 5개 플랫폼 테스트 artifact + `ARTIFACT-INFO.txt`, main artifact SHA-256 5/5 일치(#38, PR #49)
- [x] 015-G 클라우드 세션 전체 주기 + 휴대폰 병합(#39): App 연결 후 클라우드에서 push → PR #51 → 의도적 실패 차단 → 수정 → 재검사 → PO 휴대폰 Squash and merge(`4728723`). 병합 commit 5개 플랫폼 전체 검증 run 49530113694 통과
- [x] 015-H 문서 정리: [CI_CD_GUIDE.md](CI_CD_GUIDE.md)(#40) — PR #52 병합(`714733a`). 병합 후 main 전체 CI(run 49554643412)·Pages 통과, 5개 플랫폼 artifact SHA-256 기록. iOS·Android UI 입력 안정화, iOS 실패 스크린샷 파일명 수정 포함
