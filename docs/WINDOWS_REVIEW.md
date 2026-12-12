# Windows 사용자 검수 안내 (TASK 010-D, Issue #18)

TASK 010-C에서 구현한 Windows 네이티브 MVP를 사용자가 검수할 때 쓰는 자료입니다. 자동 검증 결과는 [WINDOWS_MVP.md](WINDOWS_MVP.md)에 있습니다.

## 1. 기준 빌드

| 항목 | 값 |
|---|---|
| 커밋 | `47eae14` (main) |
| CI run | [48691726706](https://github.com/JesuisJ/metro-pocket/actions/runs/48691726706): 성공. GUI 검사 200/200 × 3회 연속, 공통 로직 77/77 × 4개 환경 |
| 실행 파일 Artifact | `MetroPocket-win-x64` (68.2 MB), [직접 링크](https://github.com/JesuisJ/metro-pocket/actions/runs/48691726706/artifacts/16478012420) |
| 내부 ZIP SHA-256 | `959F3039AE5FEA07122746AB461E2307573F1ACC2C819F65A372D66F80423BE5` |
| 보관 만료 | 실행 파일: **2026-12-25 01:48 UTC**(파리 02:48)<br>스크린샷 Artifact `windows-ui-probe`: 2027-01-10 01:48 UTC |
| 구성 | x64 self-contained, unpackaged. 파일 470개, 압축 해제 시 약 171 MB. .NET 설치 불필요 |

SHA-256은 CI가 계산한 값입니다. Mac에서 내려받은 ZIP을 `shasum -a 256`으로 다시 계산해 같은 값임을 확인했습니다(2026-12-12).

## 2. 검수 페이지 (Mac에서 열기)

- 위치: `docs/review/windows/index.html`
- 열기: Finder에서 더블클릭하거나 터미널에서 `open docs/review/windows/index.html`을 실행합니다. 인터넷 연결이 필요 없고, Safari와 Chrome에서 열립니다.
- 내용:
  - 실제 Windows 앱 스크린샷 26장(`screenshots/`)
    - main run `windows-ui-probe`의 `pass3` 캡처입니다.
    - 창 내용 캡처 20장과 LCD 부분 캡처 6장입니다.
  - Concept D 기준 이미지 6장(`concept-d/`, `design/screenshots/`의 복사본)
  - 주요 기능 설명, Concept D와 다른 점
  - ZIP 다운로드와 검증 방법
  - 체크리스트: 시각적 검수 9개 + Windows PC 검수 10개
  - 피드백 입력란, "검수 결과 복사" 버튼
- 입력 내용은 그 브라우저의 localStorage에만 저장되고 외부로 전송되지 않습니다. 복사한 결과를 Claude 대화창에 붙여 넣으면 됩니다.
- 이 페이지는 검수 자료입니다. Windows 앱이나 인터랙티브 프로토타입이 아닙니다.

## 3. 검수 항목

### 시각적 검수 (스크린샷으로 판정 가능)
1. Concept D 디자인 일치(알려진 차이 목록 포함)
2. Mochi 디자인(6상태)
3. Home 화면
4. Route 화면
5. Settings 화면
6. FR/EN 텍스트
7. 화면 크기별 레이아웃(좁은 창 400px, 일반 창 1000px, 넓은 창 1280px)
8. 텍스트 잘림 및 요소 겹침
9. DEMO 및 미연결 기능 안내

### 실제 Windows PC 검수 (앱을 직접 실행해야 판정 가능)
1. 앱 실행 및 정상 종료
2. 화면 전환(탭, Ctrl+1/2/3, Tab/Enter)
3. 카운트다운 및 애니메이션(“애니메이션 효과” 설정을 따르는지 포함)
4. 주소 입력, 저장 및 재실행(가상 주소만 사용)
5. 언어 전환 및 유지(Ctrl+L 포함)
6. 키보드 입력 및 악센트(AZERTY, IME)
7. 복사·붙여넣기
8. 창 크기 변경, 최대화·복원
9. DEMO 시나리오 변경
10. 시계 일시정지 및 재개, 재시작

스크린샷으로 확인할 수 없는 2부 항목은 Windows PC에서 실제로 실행하기 전까지 사용자 검수 완료로 처리하지 않습니다. 검수 페이지는 이런 항목을 기본값 "미실행"으로 두고, 결과 요약에서 따로 집계합니다.

### Concept D와 알려진 차이 (판단 필요)

| 항목 | Concept D | Windows 앱 |
|---|---|---|
| 데스크톱 탭 위치 | 로고 옆 왼쪽 | 오른쪽 시계 옆 |
| 상단 시계 | 초 표시 없음 | 초 표시 |
| Compact 버튼 | 있음 | 없음(Compact Mode는 범위 밖) |
| 넓은 레이아웃 하단 띠 | 시간 비율 막대 | 정류장별 칩을 나열한 “Résumé” |
| M6 노선 칩 | 진한 녹색 바탕 | 밝은 녹색 바탕 |
| DEMO 배지 | 진한 녹색 바탕 | alert 색 테두리 |
| “Voir le trajet” 버튼 | 카드 너비 전체 | 내용 너비 |
| 창 제목 표시줄 | 없음 | Windows 기본 제목 표시줄 |

## 4. Windows PC에서 실행하는 방법

1. 위 직접 링크, 또는 run 페이지 하단 Artifacts에서 `MetroPocket-win-x64`를 내려받습니다. GitHub 로그인이 필요합니다.
2. 받은 파일의 압축을 풉니다. `MetroPocket-win-x64.zip`과 `MetroPocket-win-x64.zip.sha256`이 나옵니다.
3. PowerShell에서 아래 명령을 실행합니다.
   ```powershell
   (Get-FileHash .\MetroPocket-win-x64.zip -Algorithm SHA256).Hash
   ```
   결과가 1절의 값, 그리고 `.sha256` 파일 내용과 같은지 확인합니다. 다르면 실행하지 마세요.
4. `MetroPocket-win-x64.zip`을 새 빈 폴더에 풀고 `MetroPocket.exe`를 실행합니다. 관리자 권한은 필요 없습니다.
5. 검수를 마친 뒤 설정을 지우려면 `.\MetroPocket.exe --reset`을 실행합니다.

Mac에서는 실행할 수 없고, SHA-256 확인(`shasum -a 256 MetroPocket-win-x64.zip`)만 할 수 있습니다.

### 코드 서명과 SmartScreen
- 코드 서명이 없는 ZIP입니다. Microsoft Defender SmartScreen이 "Windows의 PC 보호" 경고를 띄울 수 있고, ZIP 파일 속성에 "차단 해제"가 표시될 수도 있습니다.
- **SmartScreen, Defender 등 보안 기능을 끄지 마세요.** 이 저장소 main CI run에서 받았고 SHA-256이 일치할 때만 "추가 정보 → 실행"을 선택합니다.
- 회사나 학교의 관리 PC처럼 실행 정책이 막혀 있으면 우회하지 말고 검수를 중단합니다.
- 코드 서명 도입(인증서 비용 발생 가능)은 별도 결정 사항입니다.

## 5. Artifact 만료 뒤 다시 만드는 방법

같은 소스(main)에서 실행 파일을 다시 만들 수 있습니다.

1. **GitHub Actions에서 다시 실행(권장)**
   - 저장소 → Actions → `windows` workflow → **Run workflow** → Branch `main` 순서로 실행합니다(`workflow_dispatch`).
   - 공개 저장소 표준 runner라 무료이고, 약 10분 걸립니다.
   - 새 run의 Artifacts에 `MetroPocket-win-x64`(14일 보관)와 `windows-ui-probe`(30일 보관)가 생깁니다. GUI 검사 200개 × 3회도 다시 실행됩니다.
2. **Windows PC에서 직접 빌드**
   - .NET SDK 10.0.100 이상이 필요합니다(`apps/windows/global.json`, rollForward latestFeature).
   - `apps/windows` 폴더에서 아래 명령을 실행합니다.
     ```powershell
     dotnet publish src/MetroPocket.App/MetroPocket.App.csproj -c Release -r win-x64 -p:Platform=x64 -o out\MetroPocket
     Compress-Archive -Path out\MetroPocket\* -DestinationPath MetroPocket-win-x64.zip
     (Get-FileHash MetroPocket-win-x64.zip -Algorithm SHA256).Hash
     ```
   - NuGet 패키지는 `packages.lock.json`에 고정되어 있습니다.
   - Mac에는 .NET을 설치하지 않는 방침이라 이 방법은 Mac에서 쓰지 않습니다.
3. **새로 만든 ZIP의 SHA-256은 1절의 값과 다릅니다.** 빌드할 때마다 파일 시각이 바뀌기 때문입니다. 새 ZIP은 같은 run에 들어 있는 `.sha256` 파일, 또는 직접 계산한 값과 비교합니다.

## 6. 미검증 항목

- 실제 Windows PC 실행, 사용자 직접 검수
- Windows 10, ARM64, 다중 모니터
- 배율 125%·150%·200%(HiDPI)
- 1440×900보다 큰 실제 해상도
- IME, 실제 AZERTY 키보드
- 복사·붙여넣기
- Narrator, 고대비, 터치·펜 입력
- 장시간 실행과 메모리
- SmartScreen 실제 동작
- Windows에서 UTC가 아닌 PC 시간대
- 애니메이션이 실제로 보이는 모습(속도, 부드러움)
