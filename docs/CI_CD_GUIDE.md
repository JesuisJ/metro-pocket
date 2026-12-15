# CI/CD 가이드 — Mac 없이 개발·검증·배포하기 (TASK 015)

이 문서는 Métro Pocket을 **GitHub + Claude Code 클라우드 세션 + 휴대폰**만으로 개발·검증·병합·배포하는 방법을 설명합니다.
앞부분은 CI/CD 구조이고, 뒷부분([휴대폰 사용 안내](#휴대폰-사용-안내))은 Product Owner가 휴대폰에서 따라 하는 순서입니다.

> 실제 실행 결과와 run 링크는 [TEST_REPORT.md](TEST_REPORT.md)의 TASK 015 절에 있습니다. 이 문서는 구조와 사용법만 다룹니다.

## 1. 전체 흐름

```
요청(휴대폰) → Claude Code 클라우드 세션이 코드 수정 → 비밀정보 검사(CLEAN) → claude/* 브랜치 push → PR 생성
  → ci.yml 실행(필요한 영역만) → quality gate
      실패 → 클라우드 세션이 실패 로그를 읽고 원인 분석 → 수정 → 다시 push → 자동 재검사
      통과 → 사용자가 휴대폰 GitHub에서 병합(main)
  → main에서 ci.yml 다시 실행 + 테스트 빌드 artifact 5종 + (시연 페이지가 바뀌면) Pages 배포
```

- 모든 runner는 **공개 저장소의 무료 표준 GitHub-hosted runner**입니다. self-hosted·유료(larger) runner는 쓰지 않습니다.
- 저장소 비밀(secrets)은 쓰지 않습니다. 토큰 권한은 기본 읽기 전용입니다.
- 예외는 두 곳뿐입니다.
  - Pages 배포 job: `pages: write`, `id-token: write`
  - Android 의존성 제출 job(main 전용): `contents: write`
- 모든 Action은 commit SHA로 고정합니다.

## 2. Workflow 구성

| Workflow | 실행 시점 | 하는 일 |
|---|---|---|
| `ci.yml` (**quality gate**) | 모든 PR, main push, 수동 | 변경 파일로 필요한 영역을 정하고 아래 영역 workflow를 호출한 뒤 최종 판정 |
| `secrets.yml` | main 외 모든 브랜치 push(`claude/**` 포함), gate 안에서 항상 | 전체 이력 비밀정보 검사 + self-test |
| `shared.yml` | gate에서 호출 | 기준 sweep(3개 시간대), 공통 리소스 |
| `apple.yml` | gate에서 호출 | macOS `swift test` + `.app`, iOS XCUITest 7개 |
| `android.yml` | gate에서 호출 | core 66 + APK 검사, **에뮬레이터 UI 테스트 9개 + 전체 실행 검사** |
| `linux.yml` | gate에서 호출 | GTK4 smoke, MVP 검사, **전체 GUI 검사 109개(headless Xvfb)** |
| `windows.yml` | gate에서 호출 | 공통 로직(Windows+Ubuntu), WinUI 3 앱 GUI 검사 3회 연속 |
| `demo-page.yml` | gate에서 호출 | 시연 페이지 76개 검사(원본 + 빌드된 Pages 사이트) |
| `pages.yml` | main push(시연 페이지 관련 파일), 수동 | 사이트 빌드 → **76개 검사 통과 시에만** 배포 |
| `android-deps.yml` | main push / 브랜치·PR(읽기 전용) | Android(Gradle) 의존성 그래프 제출 |

### 영역 판단 규칙 (`scripts/ci-changes.py`)
- 변경된 파일 경로로 `shared`, `apple`, `android`, `linux`, `windows`, `demo` 중 필요한 영역을 고릅니다.
  - 경로 목록은 이 스크립트의 `AREA_PATHS`에 있습니다.
- `shared/`, `.gitattributes`, gate 자체(`ci.yml`, `ci-changes.py`, `ci-artifact-info.py`)가 바뀌면 **모든 영역**을 실행합니다.
- 각 영역 workflow 파일이 바뀌면 그 영역을 실행합니다.
- 문서만 바뀐 PR은 영역 검사 없이 비밀정보 검사와 gate만 실행합니다. path filter 때문에 검사가 영원히 대기하는 일은 없습니다.
  - gate workflow 자체에는 path filter가 없습니다.
- 스크립트에는 self-test가 있고, gate의 `changes` job이 매번 먼저 실행합니다.

### quality gate 판정
- 필요한 영역이 `success`가 아니면 gate는 실패합니다. 실패, 취소, 시간 초과, 실행되지 않음 모두 해당합니다.
- 필요 없는 영역은 반드시 `skipped`여야 합니다. 이것이 "의도적 생략"입니다.
- gate는 `if: always()`로 항상 실행됩니다. 결과 표는 run의 Summary에 나옵니다.
- PR에 새 commit이 올라오면 이전 run은 취소되고 **최신 commit**으로 다시 판정합니다.
- main 보호 규칙(ruleset)이 요구하는 검사는 `quality gate` 하나입니다.

### CI 안정화 장치 (테스트 기준은 그대로)
무료 runner의 네트워크와 에뮬레이터·시뮬레이터는 가끔 앱과 무관한 이유로 실패합니다. 아래 장치는 **테스트를 다시 돌리지 않고**, 실패 판정 기준도 바꾸지 않습니다.

| 증상(실제 CI에서 관찰) | 장치 |
|---|---|
| Maven Central이 HTTP 429 `Too Many Requests` 응답 | runner 전용 init script(`scripts/ci-gradle-init.gradle`)로 Google 공식 Maven Central 미러를 먼저 사용. Gradle 다운로드 재시도 8회. SHA-256 검증(`verification-metadata.xml`)은 그대로 |
| Kotlin plugin 다운로드 실패 | 테스트 전 Gradle warm-up(다운로드만), 네트워크 오류만 최대 3회 재시도 |
| 에뮬레이터 cold boot 직후 System UI "응답 없음" | 앱 결과가 아니므로 에뮬레이터를 한 번 다시 부팅한 뒤 검사 시작. 두 번째도 같으면 실패 |
| iOS 시뮬레이터가 Home 버튼 입력을 놓침 | 앱이 여전히 전면(state 4)일 때만 Home을 한 번 더 누름. 배경 진입 검사는 그대로 |
| iOS 테스트 실패 | `.xcresult`(실패 화면 포함)를 artifact로 7일 보관 |

## 3. main 보호 규칙 (ruleset)

| 항목 | 설정 |
|---|---|
| PR 필수 | 예 (main 직접 push 불가) |
| 필수 검사 | `quality gate` |
| 필수 리뷰 수 | 0 (1인 프로젝트: 사용자가 직접 병합할 수 있어야 함) |
| force push | 금지 |
| 브랜치 삭제 | 금지 |
| 관리자 우회 | 없음 |
| 자동 병합 | 사용하지 않음 |

## 4. 테스트 빌드 artifact (CD)

PR과 main의 플랫폼 검사 job은 **검사를 통과한 바로 그 빌드**를 Actions Artifact로 올립니다.
- 이름 규칙: `metro-pocket-<플랫폼>-<prN 또는 main>-<commit SHA>`
- 각 artifact 안에는 `ARTIFACT-INFO.txt`가 있습니다. 기록 항목: 플랫폼, CPU, commit, run, runner 이미지, 크기, SHA-256, 테스트 결과, 실행 방법, 서명 상태, 보관 기간

| 플랫폼 | 파일 | CPU | 서명 | 실행 |
|---|---|---|---|---|
| macOS | `MetroPocket-macos.zip` (.app) | arm64(Apple silicon runner) | ad-hoc만, 공증 없음 | 압축 해제 → 우클릭 → 열기 |
| iOS | `MetroPocketiOS-simulator.zip` | arm64 시뮬레이터 | 기기 서명 없음 | **Mac의 시뮬레이터 전용**. 실제 iPhone에는 설치할 수 없음 |
| Android | `MetroPocket-android-debug.apk` | 공통(네이티브 코드 없음) | debug key | `adb install` 또는 휴대폰에서 직접 설치 |
| Linux | `metro-pocket-linux-x86_64.tar.gz` | x86_64 | 없음 | `run.sh` 실행. Ubuntu 24.04 이상(glibc ≥ 2.39, GTK ≥ 4.14) |
| Windows | `MetroPocket-win-x64.zip` | x64 | 없음 | 압축 해제 → `MetroPocket.exe` |

- 보관 기간
  - PR 빌드 3일, main 빌드 14일
  - 로그·스크린샷 7일
  - 공개 저장소의 artifact 저장 한도를 넘지 않도록 짧게 잡았습니다.
- 정식 코드 서명, 공증, 앱스토어, GitHub Releases 배포는 하지 않습니다.
- artifact에는 DEMO 데이터만 있습니다. API 키, 토큰, 개인정보는 넣지 않습니다.

## 5. 시연 페이지 배포 (Pages)
- `pages.yml`은 main에서 시연 페이지 관련 파일이 바뀔 때 실행됩니다. 관련 파일에는 Linux·Windows 스크린샷, 페이지 테스트, 빌드 스크립트가 포함됩니다.
- 허용 목록 사이트를 만든 뒤 **76개 페이지 검사를 통과해야만** 업로드·배포합니다.
- `github-pages` 환경은 main 브랜치만 배포할 수 있습니다. 다른 브랜치의 배포 시도는 거부됩니다(실제 확인).

## 6. 보안
- push 전 비밀정보 검사(`sh scripts/secret-scan.sh`)는 Mac과 클라우드 컨테이너 모두에서 `SECRET SCAN: CLEAN`(exit 0)이어야 합니다.
- 클라우드 컨테이너의 일반 값은 개인정보가 아니므로 제외합니다(사용자 `root`, 호스트 `vm`, `noreply@anthropic.com`).
  - 실제 개인 사용자명, 호스트명, 이메일, 경로는 계속 차단합니다.
- 검사 우회 방지
  - self-test용 환경변수(`MP_SCAN_SELFTEST`)는 실제 저장소에서 쓰면 검사가 실패합니다(exit 3).
  - `GITHUB_ACTIONS=true`를 직접 설정해도 개인정보 검사가 꺼지지 않습니다. 실제 GitHub-hosted runner에서만 꺼집니다.
- 외부(fork) PR에는 쓰기 권한이나 비밀이 주어지지 않습니다. 모든 PR job은 읽기 전용입니다.
- Dependabot alert는 켜져 있습니다. 자동 보안 업데이트와 버전 업데이트는 켜지 않았습니다.

## 휴대폰 사용 안내

### 1) 클라우드 세션 시작
- Claude 앱(또는 claude.ai/code)에서 **Claude Code**를 열고 저장소 `JesuisJ/metro-pocket`과 환경 `metro-pocket`을 고른 뒤 새 세션을 시작합니다.
- 세션은 휴대폰을 꺼도 클라우드에서 계속 실행됩니다.

### 2) 저장소 연결(처음 한 번)
- Claude GitHub App이 `JesuisJ/metro-pocket`에 설치·연결되어 있어야 클라우드 세션이 push, PR 생성, Issue 댓글을 할 수 있습니다.
  - 연결: https://claude.ai/connect-github
  - 저장소 범위는 이 저장소 하나로 제한합니다.
- App이 없으면 읽기(CI 결과·로그 조회)만 되고 쓰기는 403으로 막힙니다. 이 403은 우회하지 않습니다.
- 2026-12-15 연결 후 클라우드 세션에서 push·PR·Issue 댓글이 실제로 동작하는 것을 확인했습니다(TASK 015-G, PR #51).

### 3) 작업 지시 방법
- 한 번에 하나의 목적을 한국어로 적습니다. 예: "Settings 화면 FR 문구 'Enregistrer'를 'Sauvegarder'로 바꾸고 PR을 만들어 줘."
- 클라우드 세션은 다음 순서로 작업합니다.
  1. 최신 main에서 `claude/…` 브랜치를 만듭니다.
  2. 코드를 수정하고 비밀정보 검사를 실행합니다.
  3. push하고 PR을 만든 뒤 링크를 알려 줍니다.

### 4) 브랜치와 PR 확인
- GitHub 앱 → 저장소 → **Pull requests**에서 PR을 엽니다.
- **Files changed**에서 바뀐 파일을 확인합니다.

### 5) CI 결과 확인
- PR 화면 아래 **Checks**에서 `quality gate`가 초록 체크(통과)인지 확인합니다.
- 자세히 보려면 `ci` run → **Summary**의 "Quality gate" 표에서 영역별 결과를 확인합니다.

### 6) 실패했을 때 수정 요청
- 클라우드 세션에 "PR #N의 CI 실패 로그를 읽고 원인을 고쳐서 다시 push해 줘"라고 적습니다.
- 세션은 로그를 읽고 원인을 설명한 뒤 수정해 push합니다. 이어서 자동으로 재검사가 실행됩니다.
- 테스트를 지우거나 기준을 낮춰 통과시키지 않습니다.

### 7) 휴대폰에서 병합
- `quality gate`가 통과하면 PR 화면의 **Merge pull request** 버튼이 활성화됩니다. 실패한 PR은 병합할 수 없습니다.
- 병합 방식은 **Create a merge commit**을 권장합니다.
  - 예외: PR 안에 의도적 실패 commit(gate 시험용)이 있으면 **Squash and merge**를 고릅니다. 그래야 실패 commit이 main 이력에 남지 않습니다.
- 병합 전 확인: GitHub 설정 → Emails → **Keep my email addresses private**가 켜져 있어야 합니다. 그래야 웹 병합 commit에 개인 이메일 대신 noreply 주소가 기록됩니다.

### 8) artifact 내려받기
- 저장소 → **Actions** → 해당 `ci` run → 아래쪽 **Artifacts**에서 `metro-pocket-…` 파일을 내려받습니다.
- 휴대폰에서는 Android APK만 바로 설치할 수 있습니다. 다른 플랫폼은 해당 기기·OS가 필요합니다.

### 9) 배포 확인
- 시연 페이지가 바뀐 경우: Actions → `pages` run이 초록이면 https://jesuisj.github.io/metro-pocket/ 에 반영된 것입니다.

### 10) 권한 문제가 생겼을 때
| 증상 | 원인 | 조치 |
|---|---|---|
| 클라우드 push가 403 | Claude GitHub App 미연결 | connect-github에서 이 저장소만 연결 |
| Issue 댓글이 403 `Resource not accessible by integration` | App 권한 부족 | App 설정에서 Issues 쓰기 권한 확인 |
| `quality gate`가 계속 대기 | gate run이 시작되지 않음 | Actions에서 `ci` run 확인, 필요하면 수동 재실행 |
| PR 병합 버튼 비활성 | gate 실패 또는 진행 중 | 실패 로그로 수정 요청 |
| macOS job이 `cancelled`, 주석 `not acquired by Runner` | GitHub macOS runner 용량 부족(코드 문제 아님, 015-H에서 실제 발생) | run 페이지에서 **Re-run failed jobs** 한 번 |
| main 병합 run에서 플랫폼 job이 skipped | 변경 범위 밖이라 의도적으로 생략 | 5개 플랫폼 검증·artifact가 필요하면 Actions → `ci` → **Run workflow**(main). 이미 대기 중인 `ci` run이 있으면 그것이 시작된 뒤 실행(대기 run이 취소될 수 있음) |

### 11) 프로젝트 재개
- 새 클라우드 세션에서 "CLAUDE.md와 docs/ROADMAP.md, docs/TEST_REPORT.md를 읽고 현재 상태를 요약해 줘"라고 적으면 문서와 Git 상태로 맥락을 복구합니다.

## 7. Mac이 필요한 작업과 필요 없는 작업

| Mac 없이 가능 (클라우드 + CI) | Mac(또는 실제 기기)이 필요한 작업 |
|---|---|
| 코드 수정, 비밀정보 검사, push, PR | 실제 iPhone·iPad 설치와 검수(기기 서명 필요) |
| 5개 플랫폼 빌드와 자동 테스트(macOS·iOS도 GitHub macOS runner에서) | 화면을 직접 보고 만지는 사람의 시각 검수(VNC·시뮬레이터·에뮬레이터 화면) |
| Android 에뮬레이터 UI 테스트, Linux GUI 검사, Windows GUI 검사 | 화면 낭독기(VoiceOver·TalkBack·Orca·Narrator) 검수 |
| 시연 페이지 검사와 Pages 배포 | 정식 서명·공증·스토어 배포(이번 범위 밖) |
| 테스트 빌드 artifact 생성 | Mac 로컬 Docker/에뮬레이터 환경 유지보수 |

## 8. 비용과 한도
- 공개 저장소의 표준 runner는 무료입니다. 유료 larger runner와 self-hosted runner는 쓰지 않습니다.
- job 최대 실행 시간은 6시간입니다(이 프로젝트의 가장 긴 job은 iOS 약 30분).
- Actions cache 한도는 저장소당 10 GB이며, Gradle 다운로드 캐시만 사용합니다.
- artifact는 보관 기간을 짧게(3/7/14일) 잡아 저장량을 줄입니다.
