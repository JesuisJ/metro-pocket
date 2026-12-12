# Windows 네이티브 MVP (TASK 010-C)

> 상태: **구현 및 CI 실행 검증 완료. 사용자 최종 검수 전** (Issue #18 In Progress).
> 모든 Windows 결과는 GitHub Actions 표준 무료 runner(windows-2025)에서 실제 WinUI 3 앱을 실행해 얻었다. 실제 Windows PC와 사용자 직접 검수는 아직이다.
> 최종 CI: run [48689572339](https://github.com/JesuisJ/metro-pocket/actions/runs/48689572339) (commit 1aa4cea, success). GUI 검사 200개 × **3회 연속 통과**.
> 최신(TASK 011-B·C): run [48936769813](https://github.com/JesuisJ/metro-pocket/actions/runs/48936769813) (commit 542f692). GUI 검사 215개 × 3회 연속 통과. 복사·붙여넣기 4개, 접근성 이름 6개, 기본 설정 파일과 ACL 검사가 추가됐다. 공통 로직은 78개다.

## 1. 기술 스택 (TASK 010-B에서 확정, 변경 없음)

| 항목 | 값 |
|---|---|
| 언어 / 런타임 | C# / .NET 10 (CI SDK 10.0.405) |
| UI | WinUI 3, Windows App SDK 2.7.2 `Microsoft.WindowsAppSDK.WinUI` 구성 요소. WebView·크로스 플랫폼 UI 없음 |
| 배포 형태 | unpackaged, self-contained, win-x64 ZIP (470개 파일, 171.4 MB, ZIP 65.6 MB). .NET 설치 불필요, 코드 서명 없음 |
| 공통 로직 | `apps/windows/src/MetroPocket.Core` (TASK 010-B, 77개 테스트). 앱은 이 결과만 화면에 그린다 |
| 공유 자산 | `shared/` 디자인 토큰, FR/EN 번역, DEMO fixture, Mochi 스프라이트, 글꼴 Pixelify Sans · Press Start 2P (OFL) |
| 보안 | NuGet 잠금 파일(`RestoreLockedMode`, CI), 공식 Action SHA 고정, `permissions: contents: read`, `persist-credentials: false` |

화면 코드는 다른 플랫폼처럼 공통 결과를 그리기만 한다. 시간 계산·Mochi 상태·탑승 가능 판정은 모두 Core가 한다.

| 파일 | 역할 |
|---|---|
| `MainWindow.xaml(.cs)` | 창, 상단 바·탭, 반응형 레이아웃, 갱신 루프, 키보드 단축키, 창 크기 제한 |
| `Views.cs` | 홈·경로·설정 3개 화면, DEMO 도구 |
| `Ui.cs` | Concept D 스타일 부품(카드, 칩, 배지, 버튼, 입력칸, 시간 +1 표기) |
| `PixelCanvas.cs` | 픽셀 아이콘, Mochi(2프레임), 시뮬레이션 열차 트랙 |
| `AppState.cs` | 설정·언어·시나리오·DEMO 시계 상태 |
| `Program.cs` | 진입점, 옵션 검사, 오류 종료 코드 |

## 2. 구현 기능

**홈**
- LCD: Mochi 6상태(IDLE·READY·RUN·DEADLINE_PASSED·MISSED·UNKNOWN), 2프레임 애니메이션, 말풍선, 권장 출발까지 카운트다운(분 단위로 감소), "Pars avant 00:07+1 / 5분 여유 포함", LCD 안 DEMO 표시
- 마지막 귀가 경로 카드: 출발지 → 집, 노선 칩, 경로 출발·마지막 탑승·도착 시각(+1 표기와 설명), "경로 보기"
- 다음 출발 카드: 몇 분 후, 탑승 가능 배지(여유/빠듯/불가), 역까지 도보, 픽셀 열차 트랙 애니메이션("시뮬레이션 위치 · DEMO"), 그다음 열차, 판정 기준
- MISSED·UNKNOWN·오래된 데이터 경고, 상단 바 DEMO 칩과 DEMO 시계

**경로**
- 요약(출발·도착·소요 시간, 환승 수, 도보 시간, 권장 출발)과 자정 이후 +1 설명
- 전체 타임라인: 출발지 → 도보 → 탑승 → 승차(노선, 방향, 정거장 수) → 하차 → 환승(도보 + 대기) → … → 도착. 도보는 점선, 승차는 실선
- 막차를 놓친 경우와 데이터가 없는 경우의 안내

**설정**
- 집 주소 입력(직접 입력, 저장). 주소 검색은 "검색 미연결(DEMO)"로 비활성
- "내 위치 사용" 스위치. 끄면 출발역 직접 입력 칸이 나타남. GPS 미연결 안내
- FR/EN 전환(즉시 저장), PRIM API 미연결 안내, 저장 버튼과 상태(저장 안 됨 / 이 기기에 저장됨)
- 설정은 `%LOCALAPPDATA%\MetroPocket\settings.json`에 저장되고 다시 실행하면 복원
- DEMO 도구: 시나리오 14개(Mochi 6상태 + 자정 이후, 서머타임 시작·종료, 환승 실패, 경로 없음, 위치 거부, API 오류, 오래된 데이터), DEMO 시계 일시정지·재개·시나리오 시각으로 재시작

**창과 입력**
- 3단계 레이아웃(DESIGN.md 기준): 720px 미만 narrow(한 열 + 하단 탭), regular(LCD 왼쪽 + 카드), 1100px 이상 wide(카드 두 열 + 경로 요약 띠)
- 창을 끌어 크기를 바꾸면 즉시 레이아웃이 바뀜. 최소 크기 320 × 400. 화면보다 큰 크기를 요청하면 작업 영역 안으로 줄여서 엶
- 마우스, 휠, 키보드(Tab·Enter·Space) 지원. 단축키(macOS와 동일): Ctrl+1/2/3 화면, Ctrl+, 설정, Ctrl+L 언어, Ctrl+Shift+P DEMO 시계 일시정지, Ctrl+Shift+R 재시작, Ctrl+S 설정 저장
- 카운트다운이 바뀌어도 입력이 끊기지 않음: 설정 화면은 시계와 무관하게 다시 그리지 않고, 마우스·키를 누르고 있는 동안에는 화면 갱신을 미룬다. 다시 그릴 때 포커스와 스크롤 위치를 복원
- Windows "애니메이션 표시" 설정을 따름(끄면 Mochi와 열차가 멈춤, 실행 중에도 즉시 반영)
- 앱 아이콘: `Assets/MetroPocket.ico`(16·24·32·48·64·256 px). 32px 이상은 Mochi, 16·24px은 작은 크기에서도 읽히는 앱 로고 픽셀 아이콘. `scripts/make-windows-app-icon.py`로 생성(표준 라이브러리만 사용)
- 스크린 리더용 이름: 주요 요소에 UI Automation 이름과 AutomationId를 부여(검사에도 사용)

**실행 옵션** (`MetroPocket.exe --help`)
`--scenario=ID` `--lang=fr|en` `--screen=home|route|settings` `--size=WxH` `--pause` `--no-animation` `--reset` `--settings=FILE` `--data-dir=DIR`. 잘못된 옵션은 종료 코드 2, 데이터·글꼴 없음은 1. 오류는 `ERROR:`로 시작한다.

**구현하지 않은 것 (요청 범위 밖)**: PRIM API, GPS, 실제 주소 검색, Compact Mode, MSIX 패키지·코드 서명·스토어 배포, ARM64.

## 3. 자동 검증 (GitHub Actions)

워크플로 `.github/workflows/windows.yml`:
1. `core-ubuntu`: 공통 로직 77개 × PC 시간대 3개(UTC, Asia/Seoul, America/New_York)
2. `windows`: 공통 로직 77개(Windows 시간대 데이터) → `dotnet publish` → ZIP + SHA-256 → **GUI 검사 3회 연속**(매번 ZIP을 새 폴더에 풀어 실행) → Artifact 업로드

GUI 검사 `apps/windows/tools/ui-probe.ps1`은 Windows 기본 구성만 사용한다(UI Automation, user32 입력, System.Drawing). 입력은 실제 이벤트다(SetCursorPos + mouse_event 클릭·휠·창 테두리 끌기, SendInput 키보드). 상태 확인은 화면의 UI Automation 트리, 앱 테스트 로그(`MP_TEST_LOG`), 화면 픽셀로 한다.

| 범주 | 검사 내용 | 개수 |
|---|---|---|
| 실행 파일 | exe, 아이콘 파일, exe 안 아이콘 | 3 |
| 오류 종료 | 잘못된 옵션·시나리오·화면·크기 → 2, 데이터 폴더 없음 → 1, `ERROR:` 메시지 | 5 |
| 동작 줄이기 | "애니메이션 표시" 끔 → 실행·Mochi 정지·종료 / 검사용으로 켬 | 6 |
| 홈 (첫 실행) | 창·준비·종료 코드, 제목, 레이아웃, 애니메이션 설정, DEMO 표시, 카운트다운, +1, 말풍선, 카드 요소 12개, LCD 안 텍스트, 잘림 없음 | 27 |
| 애니메이션 | Mochi 프레임 전환, Mochi 영역·열차 트랙의 실제 화면 픽셀 변화 | 3 |
| 카운트다운 중 입력 | 65초 동안 탭 실제 클릭(분이 바뀌는 순간 포함) 누락 0, 카운트다운 17→16 | 2 |
| 경로 | 요약·타임라인·소요 시간·권장 출발·+1, 행 높이, 마지막 행까지 휠 스크롤 | 14 |
| 키보드 | Ctrl+1/3, Tab으로 버튼 포커스, Enter 실행 | 4 |
| 설정 | 요소 10개, 검색 비활성, 실제 클릭으로 포커스, 가상 주소 키 입력(악센트 포함), 입력 중 화면 갱신 없음, 위치 스위치, 출발역 입력, 저장, 저장 파일, 홈 출발지 반영 | 23 |
| DEMO 시계 | 일시정지·재개·재시작 | 7 |
| DEMO 시나리오 | 14개를 실제 클릭으로 선택 → 기대 Mochi 상태(Core 계산값)와 상황별 안내, 경로 화면의 MISSED·UNKNOWN | 16 |
| FR/EN | 영어 전환 즉시 저장, 탭·홈 문구 | 3 |
| 재실행 | 언어·주소·출발역·스위치 복원, Ctrl+L 언어 전환 | 8 |
| narrow (400 px) | 화면 높이에 맞춰 창 축소, 한 열, 하단 탭 클릭, 휠로 DEMO 도구 끝까지 스크롤 후 클릭, 잘림 없음, 행 높이 | 17 |
| wide (1280 px) | wide 레이아웃, 경로 요약 띠, 카드 나란히, 창 테두리를 마우스로 끌어 narrow → regular | 11 |
| 반복 실행 | 3회 실행·상태·정상 종료 | 12 |
| 스크린샷 | 화면 캡처 + PrintWindow, Concept D 색 비율·색상 수 검사 | 38 |
| 개인정보 | 로그에 입력한 장소 문자열 없음(길이만 기록) | 1 |
| **합계** | | **200** |

화면 해상도에 대해: runner 화면은 1024 × 768(배율 100%)이다.
- wide(1100px 이상) 검사 때만 그래픽 어댑터가 제공하는 1440 × 900 모드로 **임시 전환**하고(`CDS_FULLSCREEN`, 레지스트리 저장 없음), 끝나면 되돌린다(rc=0 확인).
- "애니메이션 표시"도 검사 중에만 켜고(`SystemParametersInfo`, 저장 안 함), 끝에서 원래 값으로 되돌린다.
- 둘 다 매 실행 후 폐기되는 runner 세션 안에서만 바뀐다.

### 최종 결과

| 항목 | 결과 |
|---|---|
| 공통 로직 | Windows 77/77, Ubuntu UTC·Seoul·New York 각 77/77 |
| 빌드 | `dotnet publish` 성공, 31초 |
| GUI 1회차 / 2회차 / 3회차 | 200/200 / 200/200 / 200/200 (SKIP 0), 각 172–181초 |
| ZIP SHA-256 | `ADCB9602F772AA6208135F6AC557720936E65358F6640989B6999C764A6ED18F` |

## 4. 발견한 결함과 수정

| run | 실패 | 원인 | 구분 | 수정 |
|---|---|---|---|---|
| 48682141658 | 빌드 | `DispatcherQueueTimer` 이름 충돌(CS0104). XAML WMC9999는 연쇄 오류 | 앱 | `Windows.System` 대신 별칭 using |
| 48682532297 | GUI 6개 | (1) 상단 탭을 스크롤 영역 안 요소로 착각해 휠을 30번 돌림 (2) 스크롤바 부품을 앱 버튼으로 집계 (3) 다시 그려진 뒤 사라진 요소 좌표(NaN) 클릭 (4) runner의 "애니메이션 표시"가 꺼져 있음 | 스크립트 3, 환경 1 | 스크롤 영역 안 요소만 스크롤, 스크롤바 부품 제외, 클릭 직전 재탐색, 애니메이션 켬·끔 둘 다 검사 |
| 〃 | — | 열차 트랙이 "애니메이션 표시" 변경을 다음 화면 갱신까지 반영 안 함 | 앱 | 매 프레임 설정을 읽도록 수정 |
| 48684122457 | GUI 2개 | (1) 화면 밖 요소는 빈 사각형(Top=+∞)이라 항상 아래로 스크롤 (2) PowerShell 변수 `$ts`가 대소문자 무시로 `$TS`(TreeScope)를 덮어씀 | 스크립트 | 스크롤 방향을 ScrollPattern 위치(읽기 전용)로 결정, 변수 이름 변경 |
| (스크린샷 직접 확인) | — | (1) LCD의 "Pars avant … · marge …" 한 줄이 LCD 양쪽에서 잘림 (2) 경로 첫 행이 약 2000px로 늘어나 나머지 타임라인이 화면 밖으로 밀림(점선을 긴 Line으로 그려 행 높이에 반영됨) | 앱 | 두 줄로 나눠 줄바꿈, 점선을 Canvas 안에 넣어 행 높이에서 제외. 같은 결함을 잡는 검사(LCD 안 텍스트, 행 높이, 마지막 행 도달) 추가 |
| 48686365954 | GUI 4개 (3회 모두 동일) | 400 × 800 창이 768px 화면보다 커서 하단 탭이 화면 밖 | 앱 | 창을 디스플레이 작업 영역 안으로 제한(`window_clamped` 로그), 검사 추가 |
| 48688439842 | 스크립트 오류 | 새로 추가한 행 높이 검사가 화면 밖 행의 빈 사각형(−∞)을 정수로 변환 | 스크립트 | 화면에 보이는 행만 측정. 위치 비교 검사 전체에 빈 사각형 방지 추가(빈 사각형이면 PASS가 아니라 FAIL) |
| 48689572339 | — | — | — | **성공, 200 × 3** |

검사 조건을 낮추거나 검사를 지운 적은 없다. 스크롤바 부품을 뺀 것은 앱 컨트롤이 아니기 때문이며, 그 대신 검사 항목은 171개에서 200개로 늘었다.

## 5. 스크린샷

- CI Artifact `windows-ui-probe`(30일 보관): `pass1/`·`pass2/`·`pass3/` 아래 `screenshots/`(회차당 44장), `logs/`(앱 로그), `ui-probe-results.txt`(검사 200개 결과)
- 받는 방법: [run 페이지](https://github.com/JesuisJ/metro-pocket/actions/runs/48689572339) 아래 Artifacts에서 `windows-ui-probe` 클릭(GitHub 로그인 필요)
- 주요 파일: `home-fr-regular`, `home-en-regular`, `home-fr-narrow`, `home-fr-wide`, `route-fr-regular`, `route-en-regular`, `route-fr-narrow`, `settings-fr-regular`, `settings-en-regular`, `settings-fr-saved`(가상 주소 저장), `settings-fr-demo-tools`, `settings-fr-narrow-demo-tools`, `mochi-IDLE`…`mochi-UNKNOWN`(LCD 6장), `home-fr-MISSED`·`UNKNOWN`·`stale-data`·`after-midnight`, `route-fr-MISSED`
- `-screen.png`는 화면에서 캡처, `-printwindow.png`는 창 내용 캡처. 창이 화면보다 큰 경우(wide)는 PrintWindow만 있다
- Claude가 최종 run의 홈(FR/EN, narrow, regular, wide), 경로, 설정, Mochi 6장, MISSED·UNKNOWN을 직접 열어 디자인과 잘림을 확인했다

## 6. 실행 ZIP 받는 방법 (사용자 검수용)

> 사용자 검수에는 main run [48691726706](https://github.com/JesuisJ/metro-pocket/actions/runs/48691726706)의 Artifact를 기준으로 삼는다. 전체 SHA-256, 만료일, 재생성 방법은 [WINDOWS_REVIEW.md](WINDOWS_REVIEW.md)에, 스크린샷 비교 검수 페이지는 `docs/review/windows/index.html`에 있다(TASK 010-D). 아래 절차의 run 48689572339은 작업 브랜치 기준이다.

1. [run 48689572339](https://github.com/JesuisJ/metro-pocket/actions/runs/48689572339) → Artifacts → `MetroPocket-win-x64`(14일 보관) 다운로드
2. 안에 있는 `MetroPocket-win-x64.zip.sha256`의 값과 ZIP의 SHA-256을 비교(PowerShell: `Get-FileHash MetroPocket-win-x64.zip`)
3. ZIP을 새 폴더에 풀고 `MetroPocket.exe` 실행(x64 Windows 10/11, .NET 설치 불필요)
4. 코드 서명이 없어 SmartScreen 경고가 나올 수 있다. SmartScreen을 끄지 말고, 출처를 확인한 경우에만 "추가 정보 → 실행"을 선택한다
5. 테스트에는 가상 주소만 입력한다. 설정을 지우려면 `MetroPocket.exe --reset`

Mac에서는 실행할 수 없다(Windows PC 또는 VM 필요, VM은 사용자 승인 전까지 진행하지 않음).

## 7. 미검증 항목

- 실제 Windows PC, 사용자 직접 검수
- Windows 10, ARM64, 다중 모니터, 배율 125%·150%·200%(HiDPI). runner는 100%만 제공
- 1440 × 900보다 큰 실제 화면 해상도(wide 레이아웃은 1280px 창으로만 검증)
- IME(한국어·일본어 입력기)와 실제 AZERTY 키보드 배열. 악센트는 유니코드 키 이벤트로만 검증
- Narrator 등 스크린 리더로 실제 읽기(UI Automation 이름은 검사로 확인)
- 고대비 테마, 다크 모드(앱은 Concept D 라이트 테마로 고정)
- 터치·펜 입력
- 장시간 실행(검사 1회 최대 약 3분)과 메모리 사용량
- SmartScreen 실제 동작(서명 없는 앱), 설치 후 시작 메뉴 등록(ZIP 배포라 없음)
- Windows에서 UTC가 아닌 PC 시간대로 앱 실행(공통 로직 테스트는 Ubuntu 3개 시간대에서 통과)
