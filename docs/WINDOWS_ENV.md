# Windows 개발 환경 검증 (TASK 010-B, Issue #18)

2026-12-10. 승인된 방식 A(GitHub Actions 표준 무료 Windows runner)로 Windows 빌드·실행·GUI 자동화를 검증하고, C# 공통 로직을 구현했다.
Mac에는 아무것도 설치하지 않았다. Windows VM, ISO 다운로드, 유료 서비스, 관리자 권한 사용 없음.
**이번 TASK는 환경 검증용 최소 WinUI 3 앱까지이며 Windows MVP UI(3개 화면)는 개발 예정이다.**

## 1. 기술 스택과 버전 (확인 근거)

| 항목 | 선택 | 근거 |
|---|---|---|
| 언어·런타임 | C# / .NET 10 (LTS) | 사용자 승인. CI에서 `actions/setup-dotnet`이 `global.json`(10.0.100, latestFeature)에 따라 SDK 10.0.405, 런타임 10.0.16 설치 |
| UI | WinUI 3 | 사용자 승인. 네이티브 Windows UI, WebView 미사용 |
| Windows App SDK | `Microsoft.WindowsAppSDK.WinUI` **2.7.2** (안정판) | NuGet 안정판 확인. 메타패키지(`Microsoft.WindowsAppSDK`)는 AI·ML·Widgets 등 불필요한 구성 요소까지 가져오므로 WinUI 구성 요소 패키지만 참조 |
| 배포 형태 | unpackaged, self-contained, win-x64, ZIP | MSIX 서명·설치 없이 압축을 풀고 바로 실행. .NET·Windows App SDK 런타임을 앱 폴더에 포함 |
| 최소 OS | Windows 10 1809 (10.0.17763) 이상 설정 | Windows App SDK 요구 사항. **Windows 10에서는 실행하지 않았다** |
| 대상 SDK | Windows SDK 10.0.26100 | runner에 설치된 SDK와 일치 |

- 전이 의존성(잠금 파일에 고정): WindowsAppSDK.Base / Foundation / InteractiveExperiences 2.7.2, Windows.SDK.BuildTools 10.0.26100.4654, BuildTools.MSIX 1.7.251221100, Microsoft.Web.WebView2 1.0.3719.77.
- WebView2는 WinUI 패키지의 의존성으로 함께 들어오며, 앱 코드는 사용하지 않는다. 테스트(`WindowsSourcesDoNotUseTheNetwork`)가 `apps/windows/src`에서 `WebView`, HTTP, 소켓, 위치 API 사용을 금지한다.

## 2. GitHub Actions runner 실제 환경 (로그에서 확인)

| 항목 | 값 |
|---|---|
| 이미지 | `windows-2025` |
| OS | Microsoft Windows Server 2025 Datacenter 10.0.26100 (64-bit) |
| CPU / RAM | AMD EPYC 7763, 4 코어 / 16 GB |
| 데스크톱 세션 | session 2, `UserInteractive=True` (서비스 세션 0이 아님 → 실제 창 생성 가능) |
| 화면 | 1024×768, 배율 100% |
| 시간대 | UTC |
| Visual Studio | Enterprise 2026 (18.12) |
| 사전 설치 .NET SDK | 8.0.x, 9.0.x, 10.0.115, 10.0.204 (사용: setup-dotnet으로 설치한 10.0.405) |

## 3. Workflow (`.github/workflows/windows.yml`)

- 실행 조건: `apps/windows/**`, `shared/**`, 글꼴, Mochi golden, workflow 파일이 바뀐 push(`main`, `task-*`)와 PR, 수동 실행. 다른 플랫폼만 바뀐 커밋에서는 실행되지 않는다.
- 보안:
  - `permissions: contents: read`
  - secrets 사용 없음
  - `persist-credentials: false`
  - 외부 Action은 GitHub 공식 3개만 사용하고 전체 commit SHA로 고정: checkout v7.0.1, setup-dotnet v6.1.0, upload-artifact v7.0.2
  - 같은 브랜치에 새 push가 오면 이전 실행 취소
  - timeout: Ubuntu 15분, Windows 45분
- NuGet 공급망:
  - 앱 프로젝트의 `packages.lock.json`에 모든 패키지의 버전과 content hash를 고정한다.
  - CI(`CI=true`)에서는 locked mode로 복원해, 잠금 파일과 다른 패키지는 거부한다.
  - NuGetAudit(전체 의존성)를 적용하며, 경고가 나면 빌드 실패.
  - **잠금 불일치를 일부러 만들어 거부되는지는 시험하지 않았다.**
- 실패 처리: 테스트·빌드·UI 검사 중 하나라도 실패하면 job이 실패한다. 산출물 업로드는 `if: always()`로 실패 시에도 남긴다.

### Job 구성
1. **core-ubuntu** (ubuntu-24.04): 공통 로직 테스트를 PC 시간대 UTC, Asia/Seoul, America/New_York에서 각각 실행한다.
2. **windows** (windows-2025): 순서는 아래와 같다.
   1. 환경 보고
   2. 공통 로직 테스트
   3. WinUI 앱 `dotnet publish`
   4. ZIP 생성 + SHA-256
   5. **ZIP을 새 폴더에 풀어** 그 실행 파일로 UI 자동화 실행
   6. 산출물 업로드

## 4. 실행 기록

| Run | Commit | 결과 | 원인·조치 |
|---|---|---|---|
| [48664560745](https://github.com/JesuisJ/metro-pocket/actions/runs/48664560745) | c19427c | 실패 (빌드) | `Application.Start(_ => { _ = new App(..); })`: 람다 매개변수 `_`가 discard가 아닌 변수로 해석되어 CS0029가 났다. 이 실패로 XAML 2단계가 `MochiView` 형식을 찾지 못했다(WMC0001, 연쇄 오류). 공통 로직 테스트는 Windows·Ubuntu 모두 통과 |
| [48665080410](https://github.com/JesuisJ/metro-pocket/actions/runs/48665080410) | cb2fa2f | 실패 (UI 스크립트) | 빌드·ZIP·창 생성·입력 전 검사 19개 통과 후 PowerShell `-f` 연산자 우선순위 오류. 스크립트 오류도 FAIL로 기록하도록 `trap` 추가 |
| [48665804421](https://github.com/JesuisJ/metro-pocket/actions/runs/48665804421) | a4e73f4 | **성공** | UI 검사 43/43. 화면 캡처에 창 바깥 테두리(바탕화면)가 일부 포함되어 다음 커밋에서 수정 |
| [48666599149](https://github.com/JesuisJ/metro-pocket/actions/runs/48666599149) | 5afc231 | **성공 (최종)** | NuGet 잠금 파일 + locked mode, 화면 캡처를 실제 보이는 창 영역(DWM)으로 제한. UI 검사 43/43 |

최종 실행 시간: Ubuntu job 21초, Windows job 약 2분 8초(publish 32초).

## 5. 결과: 빌드 / 프로세스 / GUI 구분

| 단계 | 결과 | 증거 |
|---|---|---|
| 빌드 성공 | ✅ | `dotnet publish` 성공, `MetroPocket.exe` 존재, 467개 파일 171.2 MB, ZIP 65.5 MB |
| 프로세스 실행 성공 | ✅ | ZIP을 푼 폴더에서 실행, 3회 실행 모두 종료 코드 0. 잘못된 옵션은 종료 코드 2, 데이터 폴더 없음은 1과 `ERROR:` 메시지 |
| 실제 GUI 실행 성공 | ✅ | UI Automation으로 같은 PID의 창을 찾음(2.7–4.7초). 제목 "Métro Pocket", 화면상 표시, 첫 프레임 렌더링 로그, 실제 화면 캡처의 LCD 그린 비율 82–85% |

### UI 자동화 검사 43개 (`apps/windows/tools/ui-probe.ps1`)
외부 패키지 없이 Windows 기본 구성 요소(UI Automation, user32 입력, System.Drawing)만 사용한다.

- **오류 종료 3개:** `--bogus` → 2, `--scenario=nope` → 2, 없는 `--data-dir` → 1. 모두 stderr에 `ERROR:`가 나온다.
- **첫 실행 (FR, 설정 초기화).** 다음 항목을 확인한다.
  - 창 생성, 제목, 표시, ready·rendered 로그
  - DEMO 배지
  - 공통 로직 결과: "Prépare-toi ! — Départ dans 17 min · Pars avant 00:07+1"
  - 악센트 문자열 "Réglages"
  - Mochi:
    - UI Automation 이름이 "READY frame 0/1"로 바뀐다.
    - Mochi 영역의 실제 화면 픽셀이 1.6초 동안 2가지 이미지로 바뀐다.
  - **실제 마우스 클릭**으로 입력창 포커스
  - **실제 키보드 이벤트**(SendInput, 80개 이벤트)로 가상 주소 40자 입력. UI Automation 값이 일치한다.
  - "Modifications non enregistrées." 표시
  - **실제 마우스 클릭**으로 저장: "Enregistré sur cet appareil.", 로그 `save=ok len=40`, 설정 파일 기록
  - 창 닫기(WindowPattern.Close) → 종료 코드 0, `closed=1`, `exit=0`
- **재실행 (EN).** 0.5초 만에 창이 뜬다. 저장한 주소가 복원되고 "Settings"로 표시되며 종료 코드 0.
- **세 번째 실행 (`--scenario=MISSED`).** Mochi 상태 MISSED, 종료 코드 0.
- **개인정보.** 앱 로그에는 주소 길이만 기록되고 주소 문자열은 없다(검사). 입력 주소는 가상 주소다("8 rue de l'Exemple-Côté, 94300 Vincennes").

### 스크린샷
- 실제 화면 캡처(`*-screen.png`, 886×633)와 PrintWindow 캡처(`*-printwindow.png`, 900×640)를 4장면씩, 총 8장 확보했다.
- 장면: 첫 화면, 저장 후, EN 재실행, MISSED.
- 각 이미지는 LCD 그린 비율과 색상 수로 검사한다. 검은 화면이나 단색이면 FAIL이다.
- Claude가 이미지를 직접 열어 확인한 내용: 픽셀 Mochi, Pixelify Sans 제목, 악센트, 입력한 가상 주소, 영어 전환, MISSED 자세.
- 이미지 위치: Artifact `windows-ui-probe`.

## 6. 공통 로직 (C#) 테스트

- 위치: `apps/windows/src/MetroPocket.Core`, 테스트 `apps/windows/tests/MetroPocket.Core.Tests`
  - 테스트 패키지 없이 콘솔 실행 파일로 구성. 실패 시 종료 코드 1.
- Android Kotlin core를 줄 단위로 이식했다. JSON 엄격 규칙은 Linux `mp_json.c`와 같다.
- 공통 fixture(`shared/fixtures`), 번역(`shared/translations`), 디자인 토큰, Mochi golden(macOS)을 그대로 읽는다. 복사본은 만들지 않았다.
- **77개 테스트.** 다룬 영역:
  - JSON 엄격 파싱, fixture 계약
  - Europe/Paris 변환, DST(3월·10월), 자정 이후(+1), 서비스일(04:00 기준)
  - 추천 출발 시각, 여유 5분, 탑승 판정 2분, Mochi 6상태와 경계값
  - HomeStatus, DEMO 시나리오 14개, FR/EN 번역 키, 설정 파일 저장(원자적 쓰기, 손상 파일 → 기본값)
  - Mochi 셀 golden, 타임라인
  - 소스의 네트워크·WebView·위치 API 미사용
- **시간대 일치 검증 (sweep).** 각 fixture 기준 −60~+90분, 총 1,359줄의 계산 결과에 SHA-256을 적용해, 모든 OS·PC 시간대에서 같은 값(`fa844de6…aa43`)이 나와야 통과한다.

| 환경 | PC 시간대 | 결과 | sweep |
|---|---|---|---|
| Windows Server 2025 (CI), .NET 10.0.16 | UTC | 77/77 | 일치 |
| Ubuntu 24.04 (CI), .NET 10 | UTC, Asia/Seoul, America/New_York | 각 77/77 | 일치 |
| macOS (로컬, 기존 .NET 6로 컴파일 확인만) | Europe/Paris, UTC, Asia/Seoul, America/New_York | 각 77/77 | 일치 |

- Windows에서 `Europe/Paris`는 IANA id 그대로 해석되었다(`paris=Europe/Paris -> Europe/Paris`). Windows id인 "Romance Standard Time"과 2020–2030년 매시 오프셋이 같다(`IanaAndWindowsZoneIdsAgree` 통과).
- sweep의 시각·서비스일 열을 Python `zoneinfo`로 따로 계산해 비교했다: 1,359줄 중 불일치 0건.
- **기존 플랫폼 기준과 다른 결과: 없음.** 기존 규칙은 변경하지 않았다.
- 미검증: Windows runner의 PC 시간대를 UTC 외로 바꾼 실행. 시간대를 바꾸려면 시스템 설정 변경이 필요해 하지 않았다. 다른 PC 시간대는 Ubuntu·macOS에서 검증했다.

## 7. 실행 파일 받는 방법

1. GitHub 로그인 후 [Actions run 48666599149](https://github.com/JesuisJ/metro-pocket/actions/runs/48666599149) 페이지 하단 **Artifacts**에서 `MetroPocket-win-x64`를 받는다.
   - 보관 기한: 2026-12-24까지. 이후에는 workflow를 다시 실행하면 된다.
   - 명령어로 받기: `gh run download 48666599149 -R JesuisJ/metro-pocket -n MetroPocket-win-x64`
2. 받은 파일 안의 `MetroPocket-win-x64.zip`을 원하는 폴더에 풀고 `MetroPocket.exe`를 실행한다.
   - .NET이나 Windows App SDK를 따로 설치할 필요가 없다.
   - 함께 있는 `.sha256` 파일로 무결성을 확인할 수 있다.
3. 코드 서명이 없어 SmartScreen 경고가 나올 수 있다.
4. **실제 Windows PC에서 이 ZIP을 실행해 보지는 않았다.** 검증은 CI runner(Windows Server 2025)에서만 했다.

## 8. 미검증 항목

- 실제 Windows 10/11 PC, 실제 GPU, HiDPI(125%·150%·200%). runner는 1024×768, 100%다.
- 사용자의 직접 조작 검수. CI에는 화면을 실시간으로 보고 조작할 방법이 없다.
- 한국어·프랑스어 키보드 배열과 IME. SendInput 유니코드 입력은 키보드 배열을 거치지 않는다.
- Narrator(화면 낭독기), 고대비, 다크 모드, ARM64, SmartScreen 동작, 서명.
- NuGet 잠금 불일치 시 거부 동작(설정만 확인).
- Windows MVP UI(Home / Trajet / Réglages), PRIM, GPS, 실제 주소 검색: 개발 예정.

## 9. VM(또는 실제 Windows PC)이 필요해지는 시점

- **필요하지 않은 단계:** CI만으로 MVP UI 구현, 자동 UI 검사, 스크린샷 검토를 진행할 수 있다.
- **필요해지는 시점:** **사용자 최종 검수 단계.**
  - 다른 플랫폼처럼 사용자가 직접 창을 보고 키보드(악센트, 복사·붙여넣기), 창 크기 조절, 애니메이션 체감을 확인해야 할 때다.
  - HiDPI, IME, Narrator를 검증해야 할 때도 해당한다.
- **선택지:**
  1. 사용자가 접근할 수 있는 실제 Windows PC에서 Artifact ZIP 실행. 설치 불필요. 가장 가볍다.
  2. VM(VMware Fusion, 계획 문서의 방식 B). 세부 사항은 [TASK010_WINDOWS_PLAN.md](TASK010_WINDOWS_PLAN.md) 3·7장 참고.
     - 필요한 것: Windows 11 ISO 다운로드(약 6–7 GB), 디스크 30–40 GB(추정), 검수 중 Docker Desktop 정지.
     - 현재 남은 디스크가 69 GB라 VM을 두면 약 25–30 GB만 남는다.
     - 사전 승인이 필요하다.
