# TASK 010-A — Windows 개발 환경 조사와 MVP 계획

> **2026-12-10 갱신:** TASK 010-B 완료. 방식 A로 환경 검증과 공통 로직 구현을 마쳤다. 실제 결과와 확정 버전(Windows App SDK 2.7.2 `WinUI` 구성 요소, .NET 10, unpackaged self-contained ZIP)은 [WINDOWS_ENV.md](WINDOWS_ENV.md) 참고.

작성: 2026-12-10. Issue #18. **이번 TASK는 조사와 계획만 수행했습니다.**
- 구현, 설치, 다운로드, 관리자 권한 사용, 유료 가입, 설정 변경은 하지 않았습니다.
- TASK 010-B는 사용자 승인 후 시작합니다.

표기:
- **확인됨**: 이 Mac에서 명령으로 확인한 사실
- **공식 문서**: Microsoft, GitHub, Apple, VMware, Parallels 문서 기준
- **추정**: 측정하지 않은 예상치

## 1. 현재 환경 (2026-12-10, 확인됨)

| 항목 | 결과 | 확인 방법 |
|---|---|---|
| 기종 | MacBook Pro 13형 2020 (MacBookPro16,2), Apple T2 보안 칩 | `system_profiler` |
| CPU / 아키텍처 | Intel Core i5-1038NG7, 4코어 8스레드, **x86_64**, VT-x(VMX) 지원 | `sysctl`, `uname -m` |
| macOS | 26.2 (25C56) | `sw_vers` |
| RAM | 16 GB. 측정 시 약 15 GB 사용 중(앱 + Docker), 스왑 3.7 GB / 5 GB 사용 | `top`, `vm_stat`, `sysctl vm.swapusage` |
| Docker | Docker Desktop 29.2.1, Linux VM에 8 GB·8 CPU 배정. 이미지 7.5 GB, 빌드 캐시 3.8 GB | `docker info`, `docker system df` |
| 디스크 | 데이터 볼륨 932 GB 중 **남은 공간 69 GB (93% 사용)** | `df -h` |
| .NET SDK | **6.0.428만 설치** (`/usr/local/share/dotnet`). .NET 6은 지원 종료됨 | `dotnet --list-sdks` |
| Windows 관련 도구 | 가상 머신 프로그램 없음(Parallels, VMware, VirtualBox, UTM 모두 없음). Boot Camp 지원 앱 있음(`/System/Applications/Utilities`). 원격 데스크톱 클라이언트 **Windows App 11.4.1** 설치됨. Wine, CrossOver 없음 | `/Applications` 확인, `brew list` |
| Boot Camp 파티션 | 없음 (NTFS/FAT 파티션 없음) | `diskutil list` |
| GitHub | 저장소 JesuisJ/metro-pocket **PUBLIC**, Actions 사용 가능. 기존 workflow는 `linux.yml` 1개 | `gh repo view`, `gh api` |

**판단에 영향을 주는 사실:**
- **디스크가 가장 큰 제약입니다.** 남은 공간이 69 GB라 Windows VM과 Visual Studio를 함께 두면 여유가 거의 없습니다.
- **RAM도 빠듯합니다.** 이미 스왑을 쓰는 상태라, Windows VM을 쓰려면 Docker Desktop을 멈춰야 합니다.

## 2. 공식 문서로 확인한 버전과 호환성

| 항목 | 현재 안정 버전 / 요구 사항 | 출처 |
|---|---|---|
| Windows App SDK (WinUI 3 포함) | 안정 채널 최신 **2.7.2** (2026-12-08, WinUI는 2.7.0과 동일). 010-B 시작 시 다시 확인 | [Downloads](https://learn.microsoft.com/en-us/windows/apps/windows-app-sdk/downloads), [Release channels](https://learn.microsoft.com/en-us/windows/apps/windows-app-sdk/release-channels), [GitHub releases](https://github.com/microsoft/windowsappsdk/releases) |
| 앱 실행 최소 OS | Windows 10 1809 (빌드 17763) 이상 | [Windows developer FAQ](https://learn.microsoft.com/en-us/windows/apps/get-started/windows-developer-faq), [System requirements](https://learn.microsoft.com/lb-lu/windows/apps/windows-app-sdk/system-requirements) |
| 빌드 도구 | Windows SDK 19041 이상, .NET 6 이상. 문서에 적힌 IDE는 Visual Studio 2022 17.0 이상 | 같은 System requirements 문서 |
| .NET | **.NET 10 LTS** (지원 기간 2028년 11월까지). .NET 8은 2026-11-10에 지원 종료 | [.NET support policy](https://dotnet.microsoft.com/en-us/platform/support/policy/dotnet-core), [Releases and support](https://learn.microsoft.com/en-us/dotnet/core/releases-and-support) |
| GitHub Windows runner | `windows-2025` 이미지(Visual Studio 2026). WinAppSDK C# 지원 구성 요소와 Windows SDK 26100 포함 | [Windows2025 README](https://github.com/actions/runner-images/blob/main/images/windows/Windows2025-Readme.md), [win25-vs2026 release](https://github.com/actions/runner-images/releases/tag/win25-vs2026/20261018.275) |
| Actions 비용 | 공개 저장소의 표준 hosted runner는 무료·무제한 (Windows x64는 4 vCPU, 16 GB) | [GitHub-hosted runners](https://docs.github.com/en/actions/reference/runners/github-hosted-runners), [Actions runner pricing](https://docs.github.com/en/billing/reference/actions-runner-pricing) |
| WinUI 3 빌드 OS | XAML 컴파일러와 WinUI 빌드 도구가 Windows 전용이라 macOS/Linux에서는 빌드할 수 없음. Uno, Avalonia 같은 대안은 크로스 플랫폼 UI라 금지 조건에 해당 | [microsoft-ui-xaml discussion #11100](https://github.com/microsoft/microsoft-ui-xaml/discussions/11100), [Windows UI Library](https://en.wikipedia.org/wiki/Windows_UI_Library) |
| Windows 11 CPU 요건 | Intel 10세대 Core i5 지원 목록에 있음. TPM 2.0, UEFI, Secure Boot 필요 | [Supported Intel processors](https://learn.microsoft.com/en-us/windows-hardware/design/minimum/supported/windows-11-24h2-supported-intel-processors), [Windows 11 specs](https://www.microsoft.com/en-us/windows/windows-11-specifications) |
| Windows 10 | 일반 지원 2025-10-14 종료. 개인용 ESU는 2027-10-12까지로 안내됨(날짜가 바뀐 이력이 있어 사용 시 재확인) | [End of support](https://www.microsoft.com/en-us/windows/end-of-support), [Windows 10 ESU](https://www.microsoft.com/en-us/windows/extended-security-updates) |
| 평가판 Windows | Windows 11 Enterprise 26H2 평가판, 90일, 등록 후 다운로드. Microsoft 개발자 VM 이미지는 2024-10부터 제공 중단 상태 | [Evaluation Center](https://www.microsoft.com/en-us/evalcenter/evaluate-windows-11-enterprise), [Q&A: developer VM](https://learn.microsoft.com/en-us/answers/questions/3897070/windows-11-development-environment-discontinued) |
| Boot Camp | Intel Mac에서 Windows 10 설치 안내만 있음(이 기종은 2015년 이후 MacBook Pro라 해당). Windows 11 공식 안내 없음 | [Apple: Windows 10 with Boot Camp](https://support.apple.com/en-us/102622) |
| VMware Fusion Pro | 개인·교육·상업 용도 모두 무료, Intel Mac 지원, vTPM·Secure Boot 지원 | [VMware Desktop Hypervisor FAQ](https://www.vmware.com/docs/desktop-hypervisor-faqs) |
| Parallels Desktop 26 | Intel Mac 지원, 유료(14일 체험). Windows 라이선스는 별도 | [System requirements](https://kb.parallels.com/en/131103), [Windows versions](https://docs.parallels.com/landing/pdfm-ug/v26-en-us/parallels-desktop-for-mac-26-users-guide/readme/what-versions-of-windows-you-can-install) |
| Windows 365 Business | 사용자당 월 $25.60(2 vCPU, 4 GB, 64 GB) ~ $36.00(2 vCPU, 8 GB, 128 GB). 지역별 가격은 확인 필요 | [Windows 365 Business pricing](https://www.microsoft.com/en-us/windows-365/business/all-pricing) |
| Claude Code 클라우드 | Anthropic 호스팅 Linux VM(약 4 vCPU, 16 GB, 30 GB). Windows 환경은 제공하지 않음 | [Cloud environments](https://code.claude.com/docs/en/cloud-environments), [Claude Code on the web](https://code.claude.com/docs/en/claude-code-on-the-web) |
| GUI 자동화 | Hosted Windows runner에서 UI Automation(UIA3, FlaUI)으로 표준 컨트롤 자동화 사례 있음. WinAppDriver는 유지보수 중단 | [FlaUI in GitHub Actions](https://chrismalpass.net/posts/flaui-github-actions-cicd/), [FlaUI.WebDriver](https://github.com/FlaUI/FlaUI.WebDriver) |

아직 확인하지 않은 것 (010-B에서 실제 실행으로 확인):
- hosted runner에서 WinUI 3 창이 실제로 그려지고 스크린샷이 찍히는지. 위 사례는 Win32/WPF 중심입니다.
- `dotnet build`만으로 WinUI 3 앱을 빌드할 수 있는지, 아니면 Visual Studio의 MSBuild가 필요한지.

## 3. 개발 방식 비교

### A. Mac에서 코드 작성 + GitHub Actions Windows runner에서 빌드·테스트

| 항목 | 내용 |
|---|---|
| 이 Mac에서 가능 | **가능.** 코드 작성은 Mac, 빌드·실행은 GitHub의 Windows Server 2025 |
| WinUI 3 빌드 | 가능 (공식 runner 이미지에 WinAppSDK C# 지원과 Windows SDK 26100 포함) |
| 실제 GUI 실행 | runner에서 앱 실행과 UI 자동화, 스크린샷은 가능할 것으로 보임(**추정**, 010-B에서 검증). 사람이 직접 조작할 수는 없음 |
| 사용자 직접 검수 | **불가.** 스크린샷과 자동화 결과만 볼 수 있음. 비대화형 원격 접속은 보안상 쓰지 않음 |
| 자동 테스트 범위 | 코어 단위 테스트(공통 fixture, 시간대), UIA 자동화 클릭·FR/EN·설정 저장 후 재실행, 창 크기별 배치, 스크린샷 |
| 다운로드 | Mac: 0 GB(CI만 쓸 때). 선택 사항으로 Mac용 .NET 10 SDK 약 0.2 GB(설치 후 약 0.8 GB, **추정**)를 깔면 코어 테스트를 Mac에서도 실행 가능 |
| 디스크 / RAM | Mac 쪽 거의 0 |
| 비용 | **$0** (공개 저장소 표준 runner 무료) |
| 설치·관리자 권한 | 없음. Mac용 .NET 10 SDK는 사용자 폴더(`~/.dotnet`)에 관리자 권한 없이 설치 가능하나 승인 필요 |
| 예상 시간 | 설정 1–2시간. 실행 1회당 빌드·테스트 5–10분(**추정**) |
| 제한 | Windows 11 데스크톱이 아니라 Windows Server 2025. 실제 GPU, 고해상도 화면, 창 관리 동작, 사람 검수는 불가. 반복 수정 시간이 길어짐(push → CI 대기) |

### B. 이 Intel Mac에서 Windows 가상 머신

| 항목 | 내용 |
|---|---|
| 이 Mac에서 가능 | **가능** (x86_64, VT-x). 후보: VMware Fusion Pro(무료), Parallels Desktop 26(유료), VirtualBox, UTM(무료) |
| WinUI 3 빌드 | VM 안에 Visual Studio 2026을 깔면 가능. 디스크가 부족해 **VM 안에서는 빌드하지 않고 CI 결과물만 실행**하는 것을 권장 |
| 실제 GUI 실행 | **가능** (Windows 11 x64 데스크톱. 그래픽은 가상 GPU) |
| 사용자 직접 검수 | **가능.** Mac에서 VM 창을 바로 조작 |
| 자동 테스트 범위 | VM 안에서 UI 자동화 실행 가능. Claude가 VM을 조작하려면 `vmrun` 또는 화면 제어가 필요(**미검증**) |
| 다운로드 | VMware Fusion 약 0.6–1 GB + Windows 11 ISO 약 6–7 GB(**추정**) |
| 디스크 | Windows 11 VM 약 30–40 GB(Visual Studio 없이, **추정**) + 설치 동안 ISO 7 GB. **남는 공간 69 GB → 약 25–30 GB** |
| RAM | VM에 4–6 GB 배정. 검수 중에는 Docker Desktop을 멈춰야 함(현재 Docker에 8 GB 배정) |
| 비용 / 라이선스 | Fusion 무료(다운로드에 Broadcom 계정 필요). Windows 11 Enterprise 평가판 90일 무료(Microsoft 등록 양식). Parallels는 유료 |
| 설치·관리자 권한 | **필요.** 하이퍼바이저 설치와 시스템 확장 허용(관리자 암호, 시스템 설정 승인) |
| 예상 시간 | 다운로드와 설치 2–3시간(**추정**, 네트워크 속도에 따라 다름) |
| 제한 | 디스크·RAM 여유가 작음. 평가판은 90일 후 만료되어 다시 만들어야 함. 가상 GPU라 실제 GPU 동작은 확인할 수 없음. Mac 성능이 4코어라 VM이 느릴 수 있음 |

### C. Boot Camp

| 항목 | 내용 |
|---|---|
| 이 Mac에서 가능 | 기술적으로는 가능(Boot Camp 지원 기종). 그러나 Apple 공식 안내는 **Windows 10만** 다룸 |
| WinUI 3 빌드 | Windows 안에 Visual Studio를 깔면 가능 |
| 실제 GUI 실행 | **가능.** 실제 GPU, 실제 화면에서 실행. 가장 실제 PC에 가까움 |
| 사용자 직접 검수 | 가능. 단 재부팅해 Windows로 전환해야 함 |
| 자동 테스트 범위 | Windows로 부팅한 동안 **Claude Code(macOS)가 동작하지 않아** Claude가 실행·테스트할 수 없음. 사용자가 모든 단계를 직접 해야 함 |
| 다운로드 | Windows 10 ISO 약 6 GB + Visual Studio 15–30 GB(**추정**) |
| 디스크 | Windows 파티션 최소 64 GB(Apple 안내는 128 GB 권장) → **남은 69 GB로는 사실상 불가** |
| 비용 / 라이선스 | Windows 10 정품 라이선스 필요. Windows 10은 일반 지원이 끝나 ESU 대상 |
| 설치·관리자 권한 | **필요.** 디스크 분할, 부팅 설정 변경, 드라이버 설치 |
| 예상 시간 | 3–5시간(**추정**) + 문제가 생기면 복구 |
| 제한 | Windows 11 미지원, 디스크 부족, 디스크 분할 위험, 자율 작업 불가. **권장하지 않음** |

### D. 클라우드 Windows / 원격 Windows

| 항목 | 내용 |
|---|---|
| 이 Mac에서 가능 | **가능.** 원격 클라이언트 Windows App 11.4.1이 이미 설치됨 |
| 후보 | Windows 365 Business(월 구독), Azure Windows VM(사용한 만큼 과금), 사용자가 가진 실제 Windows PC(원격 데스크톱) |
| WinUI 3 빌드 | 가능(원격 머신에 Visual Studio 설치) |
| 실제 GUI 실행 | **가능.** 실제 Windows 11, 가상 GPU |
| 사용자 직접 검수 | **가능** (원격 데스크톱) |
| 자동 테스트 범위 | 원격 머신 안에서 가능. Claude가 원격 화면을 조작하려면 화면 제어가 필요(느림). 원격 머신을 self-hosted runner로 등록하는 방식은 보안 검토가 필요해 비권장 |
| 다운로드 / 디스크 / RAM | Mac 쪽 거의 0 |
| 비용 | Windows 365 Business 월 $25.60–36.00(조직용 Microsoft 계정 필요). Azure는 시간 단위 과금으로 가격 **확인 필요**(신규 계정 크레딧은 공식 페이지 확인 필요) |
| 설치·관리자 권한 | Mac에는 없음. **외부 계정 생성, 결제 수단 등록 필요** |
| 예상 시간 | 1–2시간(계정과 설정) |
| 제한 | 유료, 결제 정보 필요, 클라우드에 코드 복사(공개 저장소라 비밀 정보는 없음). 네트워크 지연 |

### E. Claude Code Cloud + GitHub Actions

| 항목 | 내용 |
|---|---|
| 이 Mac에서 가능 | 가능(웹/원격 세션). 단 클라우드 실행 환경은 **Linux**이며 Windows가 아님 |
| WinUI 3 빌드 | 클라우드 VM에서는 **불가.** 빌드는 결국 GitHub Actions Windows runner(A)에서 함 |
| 실제 GUI 실행 / 사용자 검수 | 불가 (A와 같음) |
| 자동 테스트 범위 | A와 같음. 코어 테스트는 Linux VM에서도 실행 가능 |
| 비용 | 현재 Claude 사용량 안에서 처리. 추가 결제는 플랜에 따라 다름 |
| 장점 | Mac이 꺼져 있어도 작업과 CI 대기 가능 |
| 제한 | A에 비해 새로 생기는 능력이 없음. 저장소 접근 권한을 클라우드 세션에 줘야 함. Mac의 Docker나 VM에 접근할 수 없음 |

### 요약표

| | A. CI | B. VM | C. Boot Camp | D. 클라우드 | E. Claude Cloud + CI |
|---|---|---|---|---|---|
| 이 Mac에서 가능 | ✅ | ✅ (디스크 빠듯) | ⚠️ 디스크 부족, Win10만 | ✅ | ✅ |
| WinUI 3 빌드 | ✅ | ✅ (VM 안 VS 필요) | ✅ | ✅ | ✅ (CI) |
| 실제 GUI 실행 | 자동 실행만(**추정**) | ✅ | ✅ (실제 GPU) | ✅ | 자동 실행만 |
| 사용자 직접 검수 | ❌ (스크린샷) | ✅ | ✅ (재부팅) | ✅ | ❌ |
| Claude 자동 테스트 | ✅ | △ (`vmrun`, 미검증) | ❌ | △ | ✅ |
| 다운로드 | 0 (선택 0.2 GB) | 약 7–8 GB | 약 20–35 GB | 0 | 0 |
| Mac 디스크 | 약 0 | 30–40 GB | 64–128 GB | 0 | 0 |
| Mac RAM | 0 | 4–6 GB (Docker 정지) | 재부팅 전환 | 0 | 0 |
| 비용 | $0 | $0 (Fusion + 평가판) | Windows 라이선스 | 월 $26–36 또는 시간당 | $0 추가 |
| 관리자 권한 | 없음 | 필요 | 필요(디스크 분할) | 없음(외부 계정) | 없음 |

## 4. 추천

**추천: A를 기본 개발 경로로 하고, 사용자 검수에만 B를 쓰는 방식.**
- A: GitHub Actions `windows-2025`에서 빌드, 코어 테스트, UI 자동화, 스크린샷을 처리합니다.
- B: VMware Fusion Pro(무료) + Windows 11 Enterprise 평가판. VM 안에는 Visual Studio를 깔지 않고, CI가 만든 실행 파일 zip만 넣어 실행합니다.

이유:
1. **A는 추가 설치·비용·관리자 권한이 없습니다.** 저장소가 공개라 Windows runner가 무료이고, Linux와 같은 "CI가 자동 검증" 구조를 그대로 씁니다.
2. **A만으로는 사용자 검수가 불가능합니다.** CI 성공은 실제 실행 검증이 아니라는 프로젝트 원칙(ARCHITECTURE.md)이 있습니다. 사용자가 직접 만져 볼 실제 Windows 11 데스크톱이 필요합니다.
3. **B는 사용자 검수 수단 중 비용이 $0이고 이 Mac 안에서 끝납니다.** Visual Studio를 VM에 깔지 않으면 디스크 사용을 30–40 GB로 줄일 수 있습니다.
4. C는 디스크가 부족하고 Windows 11을 지원하지 않으며, Claude가 작업할 수 없습니다. D는 유료이고 외부 계정과 결제 정보가 필요합니다. E는 A에 더해 주는 능력이 없습니다.

대안 (사용자 결정):
- **실제 Windows PC가 있다면** B 대신 그 PC로 검수하는 것이 가장 정확합니다. CI zip을 받아 실행하기만 하면 되고 Mac 디스크도 쓰지 않습니다.
- Mac 디스크 30–40 GB를 쓰기 어렵다면 검수 기간에만 D(Windows 365 Business 1개월, 약 $26–36)를 쓰고 바로 해지합니다.

## 5. 실제 Windows GUI 검수 가능 여부

| 방식 | 사람이 직접 조작 | 실제 Windows 11 데스크톱 | 실제 GPU |
|---|---|---|---|
| A (CI) | ❌ — 자동 실행 결과와 스크린샷만 | ❌ (Windows Server 2025) | ❌ |
| B (VM) | ✅ | ✅ (평가판) | ❌ (가상) |
| C (Boot Camp) | ✅ | ❌ (Windows 10) | ✅ |
| D (클라우드/원격) | ✅ | ✅ | ❌ (클라우드) / ✅ (실제 PC) |

결론:
- **GitHub Actions 빌드 성공만으로는 사용자 검수가 불가능합니다.**
- 사용자 검수를 하려면 B, D, 또는 실제 Windows PC 중 하나가 필요합니다.
- 실제 GPU와 HiDPI 검증은 실제 Windows PC에서만 할 수 있습니다.

## 6. Windows MVP 설계 계획

### 구조
```
apps/windows/
  MetroPocket.slnx
  src/MetroPocket.Core/        net10.0, Windows 의존 없음 (Mac·Linux에서도 테스트 가능)
    Json/      System.Text.Json + 엄격 검사 (빈 입력, 잘못된 \u, 남는 데이터, 깊이 > 64 거부. Linux와 같은 규칙)
    Time/      Europe/Paris (TimeZoneInfo, IANA ID), DST, +1일 표시
    Model/ Rules/  권장 여유 5분, 탈 수 있는 여유 2분, 상태 6종 (Android/Linux core에서 옮김)
    L10n/      shared/translations/strings.json (FR/EN)
    Settings/  저장 인터페이스 (주소, 출발역, 언어, 위치 사용 여부)
    Sprite/    Mochi 셀 데이터 (골든 파일과 비교)
    Provider/  DEMO 시나리오 14개 (shared/test-fixtures)
  src/MetroPocket.App/         net10.0-windows10.0.26100.0, WinUI 3, unpackaged, self-contained
    App.xaml, MainWindow       상단 바(시계, DEMO 표시), 좁은 창은 하단 탭
    Views/HomePage, RoutePage, SettingsPage
    Controls/LcdDevice, MochiSprite, TrainTrack, Chip, Badge   Concept D 픽셀 그리기
    Theme/ (빌드 시 shared/design-tokens/tokens.json → ResourceDictionary 생성)
    Assets/Fonts/ (design/assets/fonts의 Pixelify Sans, Press Start 2P + OFL)
  tests/MetroPocket.Core.Tests/   xUnit 또는 MSTest, 공통 fixture 10개 + 기준 시점, 시간대 3개
  tests/MetroPocket.UiTests/      FlaUI (UIA3), AutomationId는 Linux 위젯 이름과 같게
```

### 기존 자원 재사용
- 그대로 읽어 씁니다: `shared/test-fixtures`, `shared/translations/strings.json`, `shared/design-tokens/tokens.json`, `shared/api-contracts`, `design/assets/fonts`, Mochi 골든 파일.
- `shared/`는 바꾸지 않습니다. 바꿔야 하면 사용자 승인과 4개 플랫폼 회귀 테스트를 거칩니다.
- 빌드 때 MSBuild가 이 파일들을 출력 폴더로 복사합니다. 파일을 두 벌 관리하지 않습니다.

### 화면과 기능
- **3개 화면** (macOS, iOS, Android, Linux와 같은 내용):
  - Home: LCD 기기, Mochi 말풍선, 카운트다운, "Pars avant", 마지막 경로 카드, 다음 열차 카드
  - Route: 요약과 타임라인
  - Settings: 주소, 위치, 수동 출발역, FR/EN, 데이터 출처, 저장, DEMO 도구
- **창 배치:** 좁은 창 < 720 px(단일 열, 하단 탭), 보통 720–1099 px, 넓은 창 ≥ 1100 px. Linux와 같은 기준입니다.
- **FR/EN:** 즉시 전환하고 저장합니다. 실행 옵션 `--lang`도 같게 둡니다.
- **DEMO:** 시나리오 14개, 시계 일시정지·재개·되돌리기. 모든 화면에 DEMO 표시.
- **설정 저장:** unpackaged 앱이므로 `%LOCALAPPDATA%\MetroPocket\settings.json`에 저장합니다(사용자 전용 폴더). 주소는 로그나 스크린샷에 남기지 않습니다.
- **접근성:** `AutomationProperties.Name`을 붙이고, 카운트다운에 `LiveSetting`을 씁니다(WinUI가 지원하며, GTK 4.14에는 없던 기능). 애니메이션 끄기 설정을 따릅니다.
- **실행 옵션:** Linux와 같은 `--scenario --lang --screen --pause --reset --size --no-animation`. 테스트 격리용으로 설정 파일 경로도 지정할 수 있게 합니다.
- **범위 밖:** PRIM, GPS, 실제 주소 검색, Compact Mode는 다른 플랫폼과 같이 "미연결" 안내만 둡니다.

### 테스트와 GUI 검증
1. 코어 테스트를 GitHub Actions의 `windows-2025`와 `ubuntu-24.04`에서 실행합니다. 결과가 macOS, Android, Linux core와 같은 값인지 확인합니다.
2. UI 자동화(FlaUI, `windows-2025`): 탭 클릭, FR/EN, 가상 주소 저장 후 재실행 복원, 시나리오 14개, 창 크기 400/1000/1280, 카운트다운 감소, Mochi 프레임 변화.
3. 스크린샷: 각 화면 FR/EN을 CI 결과물로 올리고 `docs/evidence/windows/`에 둡니다.
4. 사용자 VM 검수: CI zip을 VM에 넣어 실행합니다. 검수 항목은 Linux 12개 항목에 맞춥니다.
5. 메모리와 안정성: .NET이라 C 수준의 ASan은 해당하지 않습니다. 대신 경고를 오류로 처리하고, nullable 참조 검사와 분석기를 켭니다. 반복 화면 전환 후 메모리 증가는 확인합니다(방법은 010-D에서 정함).

### 실행 파일과 패키징
- **MVP:** unpackaged + self-contained(.NET 런타임과 Windows App SDK 포함) x64 폴더를 zip으로 만들어 CI 결과물로 올립니다. 설치 없이 실행합니다.
- **MSIX 패키징·서명·스토어 배포:** MVP 범위 밖입니다. 서명 인증서가 필요해 별도 승인 사항입니다.
- 공개 저장소 Release 업로드는 하지 않습니다(필요하면 별도 승인).

### 기존 4개 플랫폼 회귀 테스트
- **매 단계마다 실행:**
  - macOS: `swift test`
  - iOS: `scripts/build-ios-sim.sh`
  - Android: `:core:test`, `:app:assembleDebug`
  - Linux: `scripts/test-linux-app.sh`, `scripts/test-linux.sh`
- **현재 Mac에서 실행이 겹치는 문제:**
  - 문제: Windows VM과 Docker를 동시에 쓰기 어렵습니다.
  - 대응: Linux 회귀는 VM을 끈 뒤 실행하고, CI `linux` workflow로도 확인합니다.
- **변경 범위:** `apps/windows/`와 `.github/workflows/windows.yml`만 추가합니다. 다른 앱 폴더는 바꾸지 않습니다.

## 7. 예상 비용과 자원 (추천안)

| 항목 | A (기본) | B (검수용 VM) |
|---|---|---|
| 비용 | $0 | $0 (Fusion 무료, Windows 평가판 90일) |
| 다운로드 | 0 (선택 사항인 Mac용 .NET 10 SDK 약 0.2 GB) | Fusion 약 0.6–1 GB + Windows 11 ISO 약 6–7 GB |
| Mac 디스크 | 약 0 | VM 30–40 GB + 일시 ISO 7 GB (설치 후 ISO 삭제는 별도 승인) |
| Mac RAM | 0 | VM 4–6 GB, 검수 중 Docker 정지 |
| CI 시간 | 실행 1회당 5–10분(**추정**), 무료 | — |
| 작업 시간 | 아래 단계별 계획 참고 | 설치 2–3시간(**추정**) |

## 8. 사용자 승인이 필요한 사항

1. **개발 방식 선택:** 추천안(A + 검수용 B), A + 실제 Windows PC, A + D(유료) 중 하나.
2. 010-B에서 GitHub Actions `windows.yml` 추가와 Windows runner 사용. 공개 저장소라 비용은 $0.
3. (선택) Mac에 .NET 10 SDK 설치. 사용자 폴더 설치로 관리자 권한은 없고, 다운로드는 약 0.2 GB입니다. 하지 않으면 코어 테스트는 CI에서만 실행합니다.
4. B를 고르면 각각 승인이 필요합니다.
   - Broadcom 계정 생성: 사용자가 직접 합니다.
   - VMware Fusion Pro 다운로드·설치: 관리자 암호와 시스템 확장 허용은 사용자가 합니다.
   - Windows 11 Enterprise 평가판 등록과 ISO 다운로드: 약 7 GB이고, 등록 양식은 사용자가 입력합니다.
   - VM 디스크 30–40 GB 사용.
5. 기술 스택 세부 확정:
   - .NET 10 LTS + Windows App SDK 2.7.x 안정판 + WinUI 3, unpackaged self-contained 배포
   - 최소 OS는 Windows 10 1809(SDK 최소)로 두되, 검수는 Windows 11에서만
   - 테스트는 xUnit/MSTest + FlaUI
6. 외부 NuGet 패키지(Windows App SDK, 테스트 프레임워크, FlaUI)는 빌드할 때 CI에서 내려받습니다.

## 9. TASK 010-B 이후 단계별 계획

| 단계 | 내용 | 완료 조건 | 예상 시간(추정) |
|---|---|---|---|
| **010-B** CI 기반과 코어 | `apps/windows` 구조와 C# 코어(Android/Linux core를 옮김) + 코어 테스트, 빈 WinUI 3 창을 CI에서 빌드·실행·스크린샷, zip 결과물 | 코어 테스트가 Windows와 Ubuntu에서 통과, 공통 fixture 결과 일치. CI에서 WinUI 창 스크린샷 1장 확보(불가하면 원인과 대안 보고) | 4–6시간 |
| **010-C** 검수 환경 (B 선택 시) | Fusion + Windows 11 평가판 VM 준비, CI zip 실행 확인, 사용자 접속 방법 문서화 | VM에서 빈 앱 실행, 사용자 확인 | 2–3시간 (대부분 다운로드·설치 대기) |
| **010-D** Windows MVP | 3개 화면, Concept D, Mochi 6상태, DEMO 14개, FR/EN, 설정 저장, 창 배치 3종, 접근성, FlaUI 자동 검증, FR/EN 스크린샷 | CI 전체 통과, 반복 실행 안정, 4개 플랫폼 회귀 통과 | 10–14시간 |
| **010-E** 사용자 검수와 마무리 | VM(또는 실제 PC)에서 사용자 검수, 수정, 문서·Issue 정리 | 사용자 승인 후 #18 Done | 2–4시간 + 수정 |

각 단계는 이전 단계를 사용자가 승인한 뒤 시작합니다. **010-B는 아직 시작하지 않았습니다.**

## 10. 이번 TASK에서 하지 않은 것
- 다음 일은 하지 않았습니다: Windows MVP 구현, 프로그램 설치, Windows 이미지 다운로드, 유료 서비스 가입, 관리자 권한 사용, 시스템 설정 변경.
- 기존 Docker 이미지·볼륨은 삭제하지 않았습니다. 이미지 10개, 볼륨 9개이며 볼륨은 모두 이번 작업 전에 있던 것입니다.
- 기존 플랫폼 앱은 바꾸지 않았습니다.
- 조사에는 명령 출력과 웹 검색만 사용했습니다. 웹 검색 요청에는 개인정보를 넣지 않았습니다.
