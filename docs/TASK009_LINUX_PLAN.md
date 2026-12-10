# TASK 009-A — Linux 네이티브 개발 환경 조사와 계획 (2026-12-09)

상태: **TASK 009-B(환경 구축) 완료, 사용자 VNC 검수 대기 (2026-12-10).** 결과는 [LINUX_ENV.md](LINUX_ENV.md). 변경점: JSON은 json-glib로 결정(사용자 승인), Linux VNC 포트는 5901(macOS 화면 공유가 5900 사용). Métro Pocket Linux MVP(TASK 009-C)는 시작하지 않았습니다.
기술 스택(변경 없음): C · GTK 4 · CMake · Linux x86_64 · Concept D · `shared/` 자산 재사용. GitHub Issue #17.

## 1. 현재 환경 (이 Mac에서 직접 확인, 읽기 전용 명령만 사용)

| 항목 | 결과 |
|---|---|
| 기기 | MacBookPro16,2, Intel Core i5-1038NG7 (4코어 8스레드), VT-x(VMX) 지원, Hypervisor.framework 사용 가능(`kern.hv_support=1`) |
| RAM | 16 GB (Android 에뮬레이터 실행 중에는 그만큼 덜 남음) |
| macOS | 26.2 (25C56) — Intel Mac의 마지막 macOS |
| 남은 디스크 | **약 73 GiB** (2026-11-26 조사 때 약 113 GiB → Android SDK·에뮬레이터·빌드 캐시 등으로 감소) |
| C 컴파일러 | Apple clang 17.0.0 (`cc`, `gcc`도 clang) — macOS용. Linux 바이너리는 만들 수 없음 |
| CMake / Ninja / pkg-config / make | 4.1.2 / 1.12.1 / 2.5.1 / 있음 |
| Homebrew | 7.0.16. **Intel Mac은 Tier 3**: 새 미리 빌드된 패키지(bottle) 없음 → GTK4를 설치하면 glib·pango·cairo·gtk4 등을 소스에서 빌드해야 할 가능성이 큼 |
| GTK 4 | **미설치** (`pkg-config gtk4` 없음, 관련 brew 패키지 없음) |
| Docker | Docker Desktop **4.63.0** 설치됨, CLI 29.2.1. **데몬 꺼져 있음**(시작하지 않음). 기존 디스크 이미지 실제 사용량 6.4 GB. 저장된 이미지 목록은 데몬을 켜야 볼 수 있어 미확인 |
| XQuartz | **2.8.5** 설치됨 (X11 서버) |
| 가상 머신 도구 | UTM, VirtualBox, VMware, Parallels, QEMU, Lima/Colima, Multipass 모두 **미설치** |
| Valgrind | 미설치 (macOS에서는 지원도 부족) — Linux 쪽에서 사용 |

조사 중 주의: Docker 백엔드 실행 파일에 `--version`을 붙인 확인 명령이 끝나지 않아 중단했습니다. Docker가 켜지지 않았음을 프로세스 목록으로 확인했습니다(`com.docker.vmnetd`는 항상 실행되는 권한 도우미).

## 2. 후보 비교

"실제 Linux 실행"은 Linux 커널 위에서 Linux용 GTK4 바이너리가 돈다는 뜻입니다. macOS에서 GTK4를 실행하는 것(D)은 Linux 실행이 아닙니다.

| | A. Docker + Linux GUI | B. Linux 가상 머신 (UTM 등) | C. GitHub Actions | D. macOS GTK4 (보조) |
|---|---|---|---|---|
| Intel Mac 호환 | ✅ Docker Desktop Intel판 사용 중 | ✅ Intel은 x86_64 Linux를 하드웨어 가속으로 실행 | 해당 없음(클라우드) | ⚠️ Homebrew Tier 3, 소스 빌드 |
| 기존 도구 재사용 | Docker Desktop, XQuartz, macOS 화면 공유(VNC) | 없음 | gh, 저장소 | Homebrew, clang, CMake |
| 추가 설치 | 없음 (이미지만 받음) | UTM 등 VM 앱 + Ubuntu ISO | 없음 | gtk4와 의존성 수십 개 |
| 다운로드 | 약 0.5–0.8 GB (Ubuntu 24.04 기본 이미지 약 30 MB + GTK4 개발·테스트 패키지) | 약 6–7 GB (VM 앱 + Ubuntu Desktop ISO 약 6 GB + 업데이트) | 0 (러너 쪽) | 수백 MB 소스 + 빌드 수 시간 |
| 디스크 | 약 2–3 GB (이미지 + 빌드) | 25–30 GB | 0 | 2–4 GB |
| RAM | Docker VM 2–4 GB (설정 가능) | 4–6 GB | 0 | 앱만 |
| 비용 | 무료 (Docker Desktop 개인 사용 조건 확인 필요) | 무료 (UTM) | 공개 저장소 무료 | 무료 |
| 실제 Linux 네이티브 실행 | ✅ Linux 커널 + Ubuntu 사용자 공간 (데스크톱 세션 없이 X 서버만) | ✅ 완전한 Linux 데스크톱 | ✅ 빌드·테스트, 화면은 가상 디스플레이 | ❌ macOS 실행 |
| 사용자 GUI 직접 검수 | ✅ macOS 화면 공유(VNC) 또는 XQuartz 창으로 마우스·키보드 조작 | ✅ 가장 자연스러움 (실제 창 관리자, IME) | ❌ 스크린샷만 | 참고용만 |
| 자동 테스트·재현 | ✅ Dockerfile로 고정, Xvfb에서 자동 UI 테스트 | △ 수동 설치 단계가 많음 | ✅ 매 push마다 | △ |
| 장점 | 설치 없음, 작고 빠름, 재현 쉬움, 테스트와 검수 환경이 같음 | 실제 사용자 환경과 가장 비슷 (GNOME, Wayland, 입력기) | 깨끗한 환경에서 독립 검증, 기록이 남음 | 빌드 오류를 빨리 확인 |
| 단점 | 데스크톱 환경 없음(창 장식·Wayland 미검증), 화면은 VNC/X11 경유 | 설치·용량·RAM 부담, 새 도구 설치 필요 | GUI 검수 불가 (빌드 성공 ≠ 검수 완료) | Linux 검증으로 인정 불가, Tier 3 위험 |

## 3. 추천

**A (Docker + Xvfb/VNC) 를 주 개발·검수 환경으로, C (GitHub Actions) 를 독립 재현용으로 함께 사용.** B는 사용자가 "완전한 Linux 데스크톱에서의 검수"를 요구할 때만 추가. D는 사용하지 않음.

이유:
1. 새 프로그램 설치 없이 이미 있는 Docker Desktop과 macOS 기본 화면 공유(VNC 클라이언트)로 실제 Linux GTK4 앱을 보고 조작할 수 있습니다.
2. 다운로드 약 0.5–0.8 GB로 B의 10분의 1 수준이고, 남은 디스크 73 GiB에 부담이 적습니다.
3. 자동 테스트(Xvfb)와 사용자 검수(VNC)가 같은 컨테이너, 같은 바이너리에서 이루어져 "테스트에서는 되는데 사용자 환경에서는 안 됨"의 차이가 작습니다.
4. Dockerfile로 환경이 문서가 되고, 같은 정의를 GitHub Actions에서도 재사용할 수 있습니다.

화면 보기 방식(A 안에서):
- **기본:** 컨테이너 안 Xvfb + x11vnc → macOS "화면 공유" 앱으로 `vnc://localhost:5900` 접속 (Mac 설정 변경 없음, 포트는 localhost에만 공개)
- **대안:** XQuartz로 X11 창을 Mac에 직접 띄우기 — XQuartz의 "네트워크 클라이언트 연결 허용" 설정 변경이 필요해 기본안에서 제외

## 4. 설치·다운로드 목록 (승인 시 TASK 009-B에서)

| 항목 | 버전(예정) | 크기(추정) | 비고 |
|---|---|---|---|
| Docker 데몬 시작 | Docker Desktop 4.63.0 (설치됨) | 0 | 업데이트 권유가 떠도 업데이트하지 않음 |
| 기본 이미지 `ubuntu:24.04` (digest 고정) | Ubuntu 24.04 LTS, GTK 4.14 | 약 30 MB | Debian 13(GTK 4.18)은 대안 |
| apt: `build-essential cmake ninja-build pkg-config libgtk-4-dev` | Ubuntu 24.04 기본 | 약 300–450 MB | |
| apt: `xvfb x11vnc xdotool fonts-dejavu-core tzdata valgrind` | 〃 | 약 80–150 MB | 테스트·검수용 |
| (선택) `python3-dogtail` 또는 `at-spi2-core` | 〃 | 약 20–50 MB | 접근성 트리로 UI 테스트할 때만 |
| **합계** | | **약 0.5–0.8 GB 다운로드, 디스크 2–3 GB** | 정확한 값은 실행 후 측정해 기록 |

JSON 라이브러리는 추가하지 않는 것을 기본안으로 합니다(Android처럼 작은 자체 파서). `json-glib`(약 1 MB)은 대안.

## 5. 예상 작업 시간

| 단계 | 시간 |
|---|---|
| 009-B 환경 구축 (Dockerfile, 이미지 빌드, Xvfb/VNC, 최소 GTK4 창 실행·검수) | 1.5–2.5시간 |
| 009-C 핵심 로직 C 이식 + fixture 테스트 (JSON, 시간, 규칙, 설정) | 4–6시간 |
| 009-C UI (Home/Route/Settings, Mochi, 애니메이션, FR/EN, Demo 도구) | 6–9시간 |
| 자동 테스트, 메모리 검사, 스크린샷, 문서, GitHub Actions | 3–4시간 |
| **합계** | **약 15–21시간 (3–4개 작업 세션)** |

## 6. Linux MVP 구현 계획

구조 (`apps/linux`, Android의 core/app 분리와 같음):
```
apps/linux/
  CMakeLists.txt
  core/   # 순수 C11 + GLib: json.c, service_time.c, models.c, rules.c, home_status.c, settings.c, l10n.c, mochi_sprite.c, timeline.c
  app/    # GTK4 UI: main.c, home.c, route.c, settings_view.c, widgets.c (픽셀 캔버스), theme.css
  tests/  # core 단위 테스트 (GLib g_test), UI 테스트 스크립트
  Dockerfile  scripts/ (build, run-vnc, test)
```

| 기능 | 구현 방법 |
|---|---|
| Home / Route / Settings | `GtkStack` + 하단 탭(`GtkStackSwitcher` 대신 직접 만든 버튼, iOS·Android와 같은 테스트 id = `gtk_widget_set_name` + 접근성 라벨) |
| Mochi 6개 상태, 픽셀 열차 | `GtkDrawingArea` + cairo로 기존 Mochi 셀 데이터(골든 파일과 같은 좌표) 그리기 |
| 카운트다운·애니메이션 | 1초 `g_timeout_add_seconds`로 상태 계산, 프레임은 `gtk_widget_add_tick_callback`. 시스템 "애니메이션 줄이기"(`gtk-enable-animations`) 존중 |
| FR/EN 전환 | `shared/translations/strings.json`을 그대로 읽음(gettext 사용 안 함, 다른 플랫폼과 같은 원본) |
| 주소·설정 저장 | `GKeyFile` → `$XDG_CONFIG_HOME/metro-pocket/settings.ini`, 임시 파일에 쓰고 원자적 교체(`g_file_set_contents`). 권한 0600 |
| Demo 도구 | Android와 같은 14개 시나리오, 시계 일시정지·재시작 |
| 권장 출발 시각(5분), 탑승 가능 여부(2분) | Swift/Kotlin 규칙을 줄 단위로 이식, 같은 상수 |
| 자정 이후 +1 | `GDateTime` + `GTimeZone("Europe/Paris")`로 서비스일 계산, 위첨자 `+1` (Pango markup) |
| 창 크기 변경 | 최소 크기 360×640, 넓을 때 최대 폭 제한(가운데 정렬), `GtkScrolledWindow`. 작은/큰 창 스크린샷으로 확인 |
| 글꼴 | 저장소의 Pixelify Sans / Press Start 2P를 fontconfig에 앱 전용으로 등록(`FcConfigAppFontAddFile`), 시스템에 설치하지 않음 |
| 공통 fixture 검증 | 빌드 때 `shared/`를 복사하지 않고 경로로 읽음, 테스트가 10개 fixture와 모든 checkpoint를 검사 |
| 네트워크 없음 | 네트워크 API를 쓰지 않음, 소스 정적 검사 테스트(Android와 같은 방식) |

C에서 필요한 처리:
- **JSON:** 작은 자체 파서(재귀 하강, UTF-8, 정수/실수/문자열/배열/객체) + fuzz성 경계 테스트. 대안 json-glib
- **시간대:** GLib `GTimeZone`이 컨테이너의 `tzdata`를 사용 → 서머타임 전환일(fixture `dst-spring`, `dst-autumn`) 테스트로 확인. `TZ`를 바꿔도 결과가 같은지 테스트
- **설정 저장:** `GKeyFile`, 테스트는 임시 `XDG_CONFIG_HOME`에서만 실행(사용자 설정 보호)
- **UI 테스트:** (1) GTK 위젯을 직접 다루는 in-process 테스트(GTest + `gtk_test_widget_wait_for_draw`, 위젯 이름으로 찾기) (2) Xvfb에서 `xdotool`로 실제 X 이벤트 클릭·키 입력 (3) 스크린샷 비교
- **메모리 검사:** core 테스트를 AddressSanitizer + UndefinedBehaviorSanitizer로 빌드, Valgrind memcheck(GTK 억제 파일 사용). 누수 0을 기준으로 하되 GTK 내부 보고는 억제 목록으로 분리

## 7. 검증 계획 (이전 플랫폼 교훈 반영)

| 교훈 | Linux 계획 |
|---|---|
| 실행 환경이 준비됐다고 가정하지 않음 | 실행 스크립트가 Docker 데몬·이미지·Xvfb·VNC를 차례로 확인하고, 없으면 시작하거나 명확한 `ERROR:`와 0이 아닌 종료 코드 |
| 무한 대기 방지 | 모든 대기에 시간 제한(데몬 120초, 이미지 빌드 20분, 앱 창 30초) |
| Cold / Warm Start | Cold: 컨테이너 새로 시작 → 첫 창까지 시간. Warm: 앱만 재시작. 둘 다 측정해 기록 |
| 실제 키보드·마우스 입력 | 사용자가 VNC로 직접 입력칸 클릭 → Mac 키보드 입력 → 악센트(é) 입력 확인 (**macOS 입력 소스 ABC 필요 여부 확인**, Android에서 한글 입력 상태 문제 경험). 자동 테스트의 `xdotool type` 성공만으로 통과 처리하지 않음 |
| 자동 테스트와 실제 환경 차이 | 테스트(Xvfb)와 검수(VNC로 보는 같은 Xvfb)가 같은 바이너리. 차이점(창 관리자 없음, IME 없음)을 문서에 명시 |
| 사용자 설정 보호 | 테스트는 임시 `XDG_CONFIG_HOME`만 사용. 사용자가 검수에 쓰는 설정 폴더는 별도 Docker 볼륨, 테스트가 건드리지 않음 |
| 개인정보를 로그에 출력하지 않음 | 로그·테스트 출력에 설정값 대신 "있음/일치 여부"만 기록. 실제 주소 입력 금지, 가상 주소만 |
| 종료 코드와 실제 결과 | ctest 종료 코드 + 결과 개수 파싱, 앱 프로세스·창 존재 확인, 스크린샷을 직접 확인 |
| CI ≠ 검수 | GitHub Actions는 빌드·단위 테스트·Xvfb 스크린샷 산출물까지만. GUI 검수 완료는 사용자 VNC 검수로만 판단 |

## 8. 위험 요소

| 위험 | 대응 |
|---|---|
| Docker Desktop 첫 시작 때 라이선스·로그인·업데이트 안내 | 사용자에게 화면 확인 요청, 업데이트는 하지 않음 |
| Docker Desktop 개인/기업 사용 조건 | 개인·교육용 무료 조건 확인 후 진행(사용자 확인) |
| Docker VM이 RAM 2–4 GB 사용 + Android 에뮬레이터 동시 실행 시 메모리 부족 | Linux 작업 중에는 에뮬레이터 종료 권장, Docker 메모리 상한 설정 |
| VNC 화면은 데스크톱 환경 없이 앱 창만 보임 (창 장식, Wayland, 시스템 입력기 미검증) | 문서에 명시. 필요하면 B(VM)로 추가 검수 |
| VNC로 Mac 키보드 입력 시 한글 입력 소스 문제 가능 | 검수 안내에 ABC 입력 소스 명시, 화면 키보드 대체 수단 검토 |
| GTK4 소프트웨어 렌더링(가상 디스플레이에는 GPU 없음) | `GSK_RENDERER=cairo` 또는 ngl+llvmpipe, 애니메이션 성능 측정 |
| C 메모리 안전성 | ASan/UBSan/Valgrind, 문자열은 GLib API 사용 |
| Homebrew Intel Tier 3 | Mac에 GTK를 설치하지 않으므로 영향 없음 |
| 남은 디스크 73 GiB | A안은 2–3 GB. 작업 후 사용량 측정 기록 |

## 9. 사용자 승인이 필요한 사항 (TASK 009-B 시작 전)

1. 추천안(A + C) 승인 여부, B(VM) 추가 여부
2. Docker Desktop 데몬 시작과 Ubuntu 24.04 이미지·패키지 다운로드(약 0.5–0.8 GB, 디스크 2–3 GB)
3. Docker Desktop 사용 조건 확인(개인 사용)
4. 컨테이너 VNC 포트를 Mac의 localhost에만 여는 것 (외부 공개 없음)
5. GitHub Actions 워크플로 추가 (공개 저장소 무료 러너)
6. JSON: 자체 파서(기본안) 또는 json-glib
