# CI/CD 안내 — 맥 없이 휴대폰으로 개발하기 (TASK 015)

이 문서는 Mac 없이 휴대폰과 Claude Code Cloud, GitHub Actions만으로 Métro Pocket을 수정하고 검증하는 방법을 설명합니다.
실제 검증 기록과 run 링크는 [TEST_REPORT.md](TEST_REPORT.md)의 TASK 015-G·015-H 절에 있습니다.

## 1. 구조 한눈에 보기

```
휴대폰(PO) ──지시──▶ Claude Code Cloud 세션 ──push──▶ claude/* 브랜치 ──PR──▶ ci.yml (quality gate)
                                                                              │
                         PO가 휴대폰 GitHub 앱에서 Squash and merge ◀──통과───┘
                                                                              │
                                    main ──▶ ci.yml(변경 영역) + pages.yml(시연 페이지 배포)
                                         └─▶ 수동 전체 실행(workflow_dispatch): 5개 플랫폼 빌드 결과물 + SHA-256
```

- **main 보호 규칙(ruleset):** PR 필수, 필수 검사는 `quality gate` 하나, 우회 없음. main에 직접 push할 수 없습니다.
- **Claude가 하지 않는 것:** 병합, main 직접 push, force-push, 브랜치 삭제, 보안 검사 우회, 비밀정보 출력.

## 2. `ci.yml` — 품질 게이트

| job | 언제 실행 | 내용 |
|---|---|---|
| `changes` | 항상 | `scripts/ci-changes.py`가 바뀐 파일로 필요한 영역을 정한다 |
| `secrets` | 항상 | 비밀정보 검사(전체 이력) + 가짜 키 자체 검사 |
| `shared` | `shared/`, 게이트 자체가 바뀔 때 | 기준 sweep(3개 시간대), 번역 키·색 토큰·fixture |
| `apple` | Apple 코드가 바뀔 때 | macOS `swift test` + `.app`, iOS 시뮬레이터 XCUITest |
| `android` | Android 코드가 바뀔 때 | core 테스트·APK 검사, 에뮬레이터 UI 테스트 9개 + 실행 검사 39개 |
| `linux` | Linux 코드가 바뀔 때 | gtk4-smoke, mvp, 전체 GUI 검사 |
| `windows` | Windows 코드가 바뀔 때 | 공통 로직(Ubuntu 3개 시간대), WinUI 3 창 검사 |
| `demo` | `docs/demo/**`가 바뀔 때 | headless Chrome 페이지 검사 76개 (원본 + 빌드 사이트) |
| `quality gate` | 항상, 마지막 | 필요한 영역은 모두 success, 필요 없는 영역은 skipped여야 통과 |

- **PR:** 같은 PR에 새 커밋이 오면 이전 실행은 취소됩니다.
- **main push:** 병합된 변경 영역만 검사합니다. 예를 들어 시연 페이지만 바꾸면 플랫폼 job은 `skipped`입니다.
- **전체 검증:** Actions 탭에서 `ci` → **Run workflow**(main)를 실행하면 `--all`로 5개 플랫폼을 모두 돌립니다.
  - main의 `ci` 실행은 같은 동시 실행 그룹을 씁니다. 대기 중인 실행이 이미 있을 때 새로 실행하면 대기 중이던 것이 취소될 수 있으니, 앞의 실행이 시작된 뒤에 누릅니다.

## 3. 빌드 결과물 (Artifacts, TASK 015-F)

전체 검증 또는 해당 플랫폼이 필요한 실행에서 만들어집니다. 모두 **시험용 빌드**이며 서명·스토어 배포·정식 릴리스가 아닙니다.

| Artifact 이름 (main) | 내용 |
|---|---|
| `metro-pocket-macos-main-<sha>` | `MetroPocket.app` ZIP |
| `metro-pocket-ios-simulator-main-<sha>` | 시험을 통과한 iOS 시뮬레이터 앱 |
| `metro-pocket-android-main-<sha>` | 디버그 APK |
| `metro-pocket-linux-main-<sha>` | Linux 빌드 tar.gz (리소스 포함) |
| `metro-pocket-windows-main-<sha>` | Windows 앱 ZIP |

- 각 Artifact에는 `ARTIFACT-INFO.txt`가 들어 있습니다(`scripts/ci-artifact-info.py`): 플랫폼, CPU, 커밋, run 링크, 빌드 환경, 크기, **SHA-256**, 테스트 결과, 실행 방법, 서명 상태, 보관 기간.
- 보관 기간: main 14일, PR 3일.
- 정확한 이름은 run 페이지 하단 **Artifacts**에서 확인합니다.

## 4. 시연 페이지 배포 (`pages.yml`)

- main에서 `docs/demo/**` 등 페이지 관련 파일이 바뀌면 실행됩니다.
- `scripts/build-pages.py`가 allow-list로 사이트를 만들고 공개 범위를 검사합니다. 같은 페이지 검사 76개를 빌드 사이트에 실행한 뒤에만 배포합니다.
- 공개 주소: https://jesuisj.github.io/metro-pocket/

## 5. 휴대폰에서 작업하는 순서

1. **지시:** Claude 앱(Claude Code Cloud)에서 저장소 `JesuisJ/metro-pocket`으로 세션을 열고 TASK를 지시합니다.
2. **Claude가 하는 일:** `claude/*` 브랜치에서 수정 → `sh scripts/secret-scan.sh`(CLEAN 확인) → push → PR 생성 → CI 결과·실패 로그 읽기 → 수정 → 재검사 → Issue에 결과 댓글.
3. **확인:** GitHub 앱에서 PR을 열어 Checks가 모두 초록색이고 `quality gate`가 통과했는지 봅니다.
4. **병합:** PR 하단에서 **Squash and merge**를 선택합니다. 시험용 실패 커밋이 main 이력에 남지 않습니다.
5. **배포 확인:** Actions 탭에서 main의 `ci`와(페이지 변경 시) `pages`가 성공했는지 봅니다. 빌드 결과물이 필요하면 `ci` → Run workflow로 전체 검증을 실행합니다.

## 6. 권한 문제가 생겼을 때

- 클라우드 세션에서 push나 Issue 댓글이 **HTTP 403**이면 Claude GitHub App이 이 저장소에 연결되어 있지 않은 것입니다(TASK 015-G에서 실제로 발생).
- 해결: https://claude.ai/connect-github 에서 GitHub를 다시 연결하고, Claude GitHub App 설치 대상에 `JesuisJ/metro-pocket`을 포함합니다.
- Claude는 403을 다른 쓰기 경로로 우회하지 않고 오류 원문을 보고합니다.

- macOS job이 `cancelled`이고 주석에 "not acquired by Runner"가 있으면 GitHub의 macOS runner 용량 부족입니다(TASK 015-H에서 실제로 발생). 코드 문제가 아니므로 run 페이지에서 **Re-run failed jobs**를 한 번 실행합니다.

## 7. 아직 CI로 검증하지 않는 것

- 실제 기기(iPhone, Android 폰, Linux PC, Windows PC)와 화면 낭독기
- Android 실행 검사 중 PO 앱 설정 복원 1항목(로컬 전용: 로컬 40, CI 39)
- 실제 교통 데이터(PRIM, 개발 예정)
