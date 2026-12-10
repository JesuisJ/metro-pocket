# Linux 개발 환경 (TASK 009-B)

상태: **조건부 승인 (2026-12-10, Issue #17 Done).** 사용자 재검수(5902): 영어 입력·é·ç·ü 성공, ô와 복사/붙여넣기는 실패 또는 미확인 → VNC 입력 추가 개발은 중단하고 미해결 사항으로 기록(9-2절). 자동 검증 45/45(현재 46).
**갱신 (2026-12-10, TASK 009-D):** Linux MVP 사용자 검수 12/12 PASS에 "프랑스어 악센트 입력 및 복사·붙여넣기"가 포함되었습니다(9-3절). Linux DEMO MVP 최종 승인 (Issue #25 Done).
승인된 방식: A(Docker + Ubuntu 24.04 + 가상 디스플레이 + VNC) + C(GitHub Actions). VM과 macOS용 GTK4는 설치하지 않았습니다. 계획: [TASK009_LINUX_PLAN.md](TASK009_LINUX_PLAN.md)

## 1. 사용 방법

```sh
sh scripts/linux-env.sh run      # Docker 시작 → 이미지 → 컨테이너 → apps/linux 빌드 → Métro Pocket 창 → VNC 접속 안내 (TASK 009-C부터)
sh scripts/linux-env.sh run --scenario=RUN --lang=en   # 앱 옵션 전달 (목록: LINUX_MVP.md)
sh scripts/linux-env.sh smoke    # 009-B의 최소 GTK4 검증 앱 실행 (환경 확인용)
sh scripts/test-linux.sh         # 환경 자동 검증 46개(최소 GTK4 검증 앱), 종료 코드 0 = 전부 통과
sh scripts/test-linux-app.sh     # Métro Pocket Linux MVP 자동 검증 94개 (LINUX_MVP.md)
sh scripts/linux-env.sh vnc      # 접속 방법 + VNC 비밀번호를 Mac 클립보드에 복사 (화면·로그에 출력하지 않음)
sh scripts/linux-env.sh new-password  # VNC 비밀번호 교체 (출력하지 않음)
sh scripts/linux-env.sh restart-app   # 앱만 다시 실행 (warm start)
sh scripts/linux-env.sh status | versions | stop-app | down
```

화면 보기: macOS **화면 공유(Screen Sharing)** 앱 → 아래 주소 → 비밀번호 칸에 붙여넣기(`sh scripts/linux-env.sh vnc`가 클립보드에 복사).
- **`vnc://localhost:5902`** (유일한 검수 포트) — Mac Option 키보드: Option을 Mac처럼 처리 (ABC 입력 소스에서 Option+e 다음 e = é, Option+c = ç, Option+u 다음 u = ü, Option+i 다음 o = ô는 미확인)
- 이전의 5901(표준 키보드 방식)은 검수 결과 필요가 없어 **비활성화**(2026-12-10). 테스트가 5901이 닫혀 있음을 확인
- 검수용 키 기록(`MP_KEYLOG`, `keylog`)과 클립보드 브리지 로그는 **제거**(2026-12-10). 클립보드 브리지 자체는 유지
- 복사/붙여넣기: Linux 안에서는 **Ctrl+C / Ctrl+V**. Mac→Linux는 Mac에서 ⌘C 후 Linux에서 Ctrl+V. Linux→Mac은 Linux에서 Ctrl+C 후 Mac에서 ⌘V — 단, **접속 후 15초가 지난 뒤**부터 전달됨(x11vnc 0.9.16에 고정된 규칙)
- 5900이 아닌 5902를 쓰는 이유: 이 Mac은 macOS 자체 화면 공유가 켜져 있어 5900을 이미 사용 중입니다(시스템 설정은 바꾸지 않음)
- 가상 화면에는 창 관리자가 없어 앱 창에 제목 표시줄이 없고 왼쪽 위에 붙어 있습니다. Métro Pocket 종료는 **Ctrl+Q**(검증 앱은 "Quitter / Quit" 버튼)
- 컨테이너에는 빌드에 필요한 폴더만 **읽기 전용**으로 연결: `apps/linux`, `shared`, `design/assets/fonts`, Mochi 골든 파일, `tools/linux-smoke` (테스트가 확인)
- 프랑스어 악센트를 Mac 키보드로 입력할 때는 macOS 입력 소스를 ABC(또는 French)로 바꾼 뒤 입력합니다(한글 입력 소스는 확인하지 않음)

## 2. 구성 파일

| 파일 | 역할 |
|---|---|
| `tools/linux-env/Dockerfile` | Ubuntu 24.04(digest 고정) + 빌드 도구 + GTK4/json-glib 개발 패키지 + Xvfb/x11vnc/xdotool/xwd + tzdata + Valgrind. 빌드 문맥은 이 폴더뿐 |
| `tools/linux-env/session.sh` | 컨테이너 시작: 가상 디스플레이 :1(1280×800) → 호스트가 비밀번호를 넣은 뒤에만 VNC 시작 |
| `tools/linux-env/ci-check.sh` | GitHub Actions 안에서 빌드·테스트·GUI 확인 |
| `tools/linux-smoke/` | 검증용 최소 GTK4 앱 `mp-smoke`(창, 글자, 버튼, 입력, 악센트, 애니메이션, 종료 버튼) + 환경 단위 검사 `smoke-test`. **Métro Pocket MVP 아님** |
| `scripts/linux-env.sh` | 실행·관리 명령 (위 1절) |
| `scripts/test-linux.sh` | 자동 검증 |
| `scripts/vnc-check.py` | 최소 VNC 클라이언트: 비밀번호 로그인, 화면 읽기, VNC로 클릭·키 입력 (화면 공유 앱과 같은 경로) |
| `scripts/xwd2png.py` | X 화면 덤프 → PNG (표준 라이브러리만) |
| `.github/workflows/linux.yml` | GitHub Actions (읽기 권한만, 비밀정보 없음, 무료 러너) |

## 3. 보안 설정 (자동 검증 항목)

- 컨테이너: privileged 아님, 모든 capability 제거(`--cap-drop ALL`), `no-new-privileges`, 일반 사용자 `ubuntu`(uid 1000), 메모리 3 GB·CPU 4·프로세스 512개 제한
- 마운트: 모두 읽기 전용. 009-B는 `tools/linux-smoke` 하나, 009-C부터 `apps/linux`, `shared`, `design/assets/fonts`, Mochi 골든 파일 1개 추가(빌드 입력만). Docker 소켓, SSH 키, Claude 설정, 홈 폴더는 연결하지 않음
- VNC: Mac의 `127.0.0.1:5902`에만 공개. Wi-Fi 주소로는 접속 불가 확인. 비밀번호 인증만 허용(인증 없음 방식 없음), 틀린 비밀번호 거부 확인
- VNC 비밀번호: 무작위 8자(VNC 프로토콜 최대 길이), `~/Library/Caches/metro-pocket/linux/vnc-password`(폴더 0700, 파일 0600, 저장소 밖). **2026-12-10 교체**(이전 비밀번호가 대화에 출력되었기 때문). 이제 어떤 명령도 비밀번호를 출력하지 않고, 테스트가 run 출력·테스트 로그에 비밀번호가 없음을 확인
- 키 기록과 클립보드 로그 없음(테스트로 확인). 클립보드 내용은 브리지의 메모리에만 있음
- 앱은 입력 내용을 기록하지 않음. 자동 테스트일 때만(`MP_SMOKE_LOG`) 가상 텍스트를 컨테이너 안 테스트 로그에 기록
- 기존 Docker 이미지 8개·볼륨 9개(다른 프로젝트)는 건드리지 않음

## 4. Docker Desktop

- 4.63.0 (build 220185), 엔진 29.2.1, 커널 6.12.72-linuxkit, x86_64. 업데이트는 설치하지 않음
- 이용 조건: [Docker Desktop license agreement](https://docs.docker.com/subscription/desktop-license/) — 개인 사용, 교육, 비상업 오픈소스, 소규모 기업(250명 미만 **그리고** 연 매출 1,000만 달러 미만)은 무료. 개인 프로젝트로 무료 범위
- 2026-12-09: 시작 직후 업데이트 설치 파일(632 MB, `/var/folders/…/T/DockerDesktopUpdates/Docker (247973).dmg`)을 자동 다운로드하고 설치 준비까지 함(설치는 안 됨). 2026-12-10 확인 시 Mac 재시작 후 이 파일과 준비 폴더(`T/com.docker.install`)가 이미 없음(삭제하지 않았음). 2026-12-10 시작 때는 업데이트를 "발견"만 하고 다운로드하지 않음(로그 확인)
- 자동 다운로드 설정: 설정 파일이 macOS 보호 영역이라 확인 불가 → 사용자가 Docker Desktop 설정 → Software updates에서 확인

## 5. JSON 라이브러리 (결정: json-glib, 사용자 승인 2026-12-10)

| | json-glib 1.8.0 | 직접 구현 |
|---|---|---|
| 추가 다운로드 / 디스크 | 174 kB / 1.1 MB (apt 계산값) | 0 |
| 라이선스 | LGPL-2.1-or-later (동적 링크) | 프로젝트 라이선스 |
| 안정성 | GNOME 프로젝트, 2007년부터 유지, GLib/GObject 생태계 | 새 코드, 검증 이력 없음 |
| 구현 시간 | 거의 0 | 파서 + 오류 처리 + 테스트 3–5시간 |
| 메모리 안전성 | 성숙한 코드 | C 문자열·재귀·숫자 경계를 전부 직접 책임 (가장 위험한 부분) |

**실측한 json-glib 동작 (TASK 009-C에서 앱이 직접 처리해야 함):**
- 잘못된 JSON 5종(`{`, `[1,`, `{"a":}`, `{"a":1,}`, `[1 2]`)은 오류로 거부
- **빈 입력이나 공백만 있는 입력은 "성공"으로 돌려주고 root가 NULL** → 앱은 root NULL을 오류로 처리해야 함
- **잘못된 `\u` 이스케이프(`"\uZZZZ"`)를 오류 없이 받아들이고 `\u`를 버림("ZZZZ")** → 결과는 여전히 올바른 UTF-8, 충돌 없음. 앱은 값 검증(역 이름, 시간 형식)을 따로 해야 함
- 위 내용은 `tools/linux-smoke/smoke_test.c`가 고정해 두었으므로 json-glib 동작이 바뀌면 테스트가 실패함

## 6. 버전 (`sh scripts/linux-env.sh versions`, 2026-12-10)

| 항목 | 버전 |
|---|---|
| 기본 이미지 | `ubuntu:24.04` @ `sha256:168a88cc61bdd95c8f871e3903d4e0a525e340c2b28a70dadd6d1503ecc7c391` → Ubuntu 24.04.5 LTS, x86_64 |
| gcc / CMake / Ninja | 13.3.0 / 3.28.3 / 1.11.1 |
| GTK / GLib / json-glib | 4.14.5 / 2.80.0 / 1.8.0 |
| Valgrind | 3.22.0 |
| Xvfb / x11vnc / xdotool | 21.1.12-1ubuntu1.9 / 0.9.16-10 / 3.20160805.1-5build1 |
| tzdata | 2026f-0ubuntu0.24.04.1 (Europe/Paris) |
| Docker | Desktop 4.63.0, 엔진 29.2.1 |

패키지는 하나씩 고정하지 않았습니다(Ubuntu 보안 업데이트가 교체하기 때문). 기본 이미지는 digest로 고정되어 있고, 빌드할 때마다 위 명령으로 실제 버전을 확인합니다.

## 7. 다운로드·디스크·RAM (실측)

| 항목 | 값 |
|---|---|
| `ubuntu:24.04` 기본 이미지 | 30 MB (2026-12-09) |
| 이미지 빌드 (2026-12-10, 패키지 250 MB + 색인) | **304 MB** (Mac 네트워크 수신량으로 측정) |
| 이후 이미지 재빌드 3회 | 0 MB (패키지 단계 캐시 재사용) |
| 2026-12-09 크기 계산 실수(실제 설치됨) | 약 295 MB |
| Docker Desktop 자동 업데이트 (2026-12-09) | 632 MB |
| **TASK 009-B 누적** | 12-09 약 1,013 MB(다른 앱 트래픽 포함) + 12-10 Docker 시작 5 MB + 빌드 304 MB = **약 1.32 GB** (한도 1.5 GB 이내) |
| 디스크: 새 이미지 | 364 MB (압축 해제 1 GB+) |
| 디스크: Docker 가상 디스크 `Docker.raw` | 6.4 GB → 8.9 GB (**+2.5 GB**) |
| RAM: 컨테이너(Xvfb + x11vnc + 앱) | 약 38 MB |
| RAM: Docker VM 안에서 실제 사용 | 781 MB (+ 파일 캐시 3.1 GB) |
| RAM: Mac에서 본 Docker VM 프로세스 | 이미지 빌드 직후 약 7.0 GB(빌드 때 쌓인 파일 캐시를 macOS가 바로 돌려받지 않음, Docker Desktop 메모리 한도 8 GB 설정) → **`docker desktop restart` 후 VM 1.6 GB, Docker 전체 2.5 GB**(목표 2–4 GB 이내). 빌드 중에도 4 GB 안으로 묶으려면 사용자가 Docker Desktop 설정 → Resources → Memory를 4 GB로 낮추면 됨(권장, 선택) |

## 8. 검증 결과

`sh scripts/test-linux.sh` → **45/45 통과, 종료 코드 0** (2026-12-10, 5902 단일 포트·로그 제거 후. 이전 47개 중 5901 전용 항목은 5902 항목으로 통합). 로그: `~/Library/Caches/metro-pocket/linux/test-linux.log`

| 구분 | 항목 |
|---|---|
| Cold start | 컨테이너 정지 상태에서 `run` → 창 표시까지 약 3.2–4.0초 (이미지가 있을 때) |
| Linux 확인 | Ubuntu 24.04 x86_64, GTK 4.x, GLib 2.x, TZ=Europe/Paris, 앱이 ELF x86-64 Linux 실행 파일 |
| 단위 검사 | ctest 100% (파리 서머타임 전환 3시점, ISO 8601, json-glib, UTF-8) |
| ASan + UBSan | 빌드 성공, 단위 검사 오류 없음. **음성 대조:** 일부러 넣은 heap overflow, signed overflow, 메모리 누수를 ASan, UBSan, LeakSanitizer가 각각 잡음(컨테이너 안에서 LeakSanitizer도 동작) |
| Valgrind | 단위 검사 오류·확정 누수 없음. 음성 대조: invalid write와 8 bytes 누수 검출, 종료 코드 9 |
| GUI (xdotool, X 서버 경유) | 창 정확히 1개, 버튼 3회 클릭 → 3, `Opéra Châtelet çà` 입력, Backspace 2회, `ê` 추가, 애니메이션 프레임 변화, 오류 출력 없음 |
| GUI (VNC 5902, 문자로 보낸 악센트) | 틀린 비밀번호 거부, 5901 닫힘, 비밀번호 로그인, 화면 색 일치, 클릭 → 1, 악센트 문자 → `Gare de l'Est éèêàçôùÉ`, 입력 중 키보드 맵 변경 0회 |
| GUI (VNC 5902 Mac Option) | Option(Meta/Alt로 전송)+e e, +c, +i o, +` a, +u u, Shift 대문자·기호 → `Opera éçôàü Nord!` |
| 클립보드 (VNC) | Mac→Linux: Latin-1로 보낸 `Gare du Nord é`, UTF-8로 보낸 `Opéra œ € 한` 붙여넣기. Linux→Mac: `Châtelet ç`(Latin-1 뷰어), `Gare œ`(UTF-8 뷰어). Linux 안 복사·붙여넣기 `OpéraOpéra`. 브리지 로그에 내용 없음 |
| 종료·warm start | 앱의 종료 버튼 → 프로세스 종료·창 사라짐 → `restart-app`으로 1초 안에 다시 표시 |
| 오류 처리 | 컨테이너가 꺼진 상태에서 `restart-app` → `ERROR:` 메시지와 종료 코드 1(기다리지 않음). 모든 대기에 시간 제한 |

GitHub Actions: run 48560051957 (commit 32d3cf0) **success, 65초**. 로그에서 Ubuntu 24.04.5, GTK 4.14.5, ctest 4/4, ASan/UBSan, Valgrind, GUI 확인 통과를 직접 확인. 무료 GitHub 호스팅 러너, 권한 `contents: read`, 비밀정보 없음. 다른 플랫폼 워크플로는 없음(기존 워크플로 영향 없음)

증거 화면: [evidence/linux/smoke-app-typed.png](evidence/linux/smoke-app-typed.png) (가상 텍스트만)

**자동 검증과 사용자 검증의 차이:** xdotool과 VNC 키 이벤트는 X 서버로 키 기호(keysym)를 직접 보냅니다. 사용자가 Mac 키보드로 누른 키를 macOS 화면 공유 앱이 keysym으로 바꾸는 단계(특히 Option 조합 악센트, 한글 입력 소스)는 자동으로 확인할 수 없어 **사용자 검수 항목**입니다.

## 9. 문제와 해결

| 문제 | 원인 | 해결 |
|---|---|---|
| `run`이 `NAME�: unbound variable`로 실패 | macOS `/bin/sh`가 `$NAME…`의 `…`(UTF-8) 일부를 변수 이름으로 읽음 | `${NAME}…`로 중괄호 사용 |
| 컨테이너 시작 실패: 5900 사용 중 | macOS 화면 공유가 5900 사용 | Linux VNC를 5901로 (`MP_VNC_PORT`로 변경 가능) |
| 앱이 2개 실행됨 | `pkill -x metro-pocket-smoke`가 아무것도 못 찾음: Linux 프로세스 이름은 15자로 잘림 | 실행 파일 이름을 `mp-smoke`로, 종료 후 사라질 때까지 대기, 테스트에 "창 정확히 1개" 검사 추가 |
| 앱 경고 3종(DRI3/EGL, session bus, 접근성 bus) | GPU 없음, D-Bus 세션 없음, at-spi 없음 | `GDK_DEBUG=gl-disable`, `dbus-run-session`(이미 설치됨), `GTK_A11Y=none`(접근성은 009-C에서 at-spi2-core와 함께 확인) |
| 화면 캡처 변환 실패 | Xvfb 덤프가 픽셀당 24비트 | 변환기에 24비트 지원 추가 |
| json-glib 테스트 실패 | 빈 입력·잘못된 `\u`를 json-glib이 허용 (5절) | 실제 동작을 테스트로 고정, 009-C 처리 사항으로 기록 |
| 다운로드 크기 계산이 실제 설치가 됨 (12-09) | `-y`와 `--assume-no`를 함께 사용 | 크기 계산은 `--simulate`만 사용 |

## 9-1. 사용자 1차 검수의 입력 문제 (2026-12-10)

사용자 결과: 접속·화면·마우스·일반 문자·애니메이션·종료/재실행 성공. **악센트 직접 입력 실패, 복사/붙여넣기 실패.**

| 문제 | 원인 (실측) | 어느 쪽 문제인가 | 해결 |
|---|---|---|---|
| 악센트가 들어가지 않거나 처음 한 번 사라짐 | Xvfb 기본 키보드 맵(US)에 é 등이 없어 x11vnc가 입력 도중 키를 맵에 추가함 → GTK가 맵이 바뀌는 순간의 키를 버림. 같은 입력이 두 번째에는 성공 | x11vnc + Xvfb 설정 (GTK4 자체 문제 아님) | 모든 프랑스어 문자와 Mac Option 층을 미리 넣은 키보드 맵(`tools/linux-env/xkb/symbols/metropocket`)을 시작 시 적재 |
| 키보드 맵이 시작 직후 사라짐 | Xvfb는 마지막 X 클라이언트가 끊기면 초기화되어 맵이 US로 돌아감 | Xvfb 기본 동작 | `Xvfb -noreset` |
| Option+e 다음 e(ABC 입력 소스)가 é가 안 됨 | 화면 공유 앱은 Option을 Meta(또는 Alt) 키로 보내는 것으로 알려짐([참고](https://runz0rd.github.io/posts/macos-vnc)). x11vnc 표준 방식은 "e를 원한다"는 뜻으로 받아 Option을 일부러 떼고 e를 입력함 | VNC 표준 방식의 한계 | 5902 포트: Option(Meta/Alt) → Linux 3단계 키, 키 보정 끔(`-noxkb -nomodtweak`). 대신 Shift 없이 대문자·기호를 보내는 뷰어에는 맞지 않아 5901(표준)과 함께 제공 |
| 복사/붙여넣기가 전혀 안 됨 | x11vnc 0.9.16은 옛 로그인 화면 대비로 **뷰어가 45초 연결된 뒤에야** 클립보드 창을 만듦. Linux→Mac은 **접속 15초 후**부터만 보냄(코드에 고정) | x11vnc 제한 | `X11VNC_AVOID_WINDOWS=never`로 45초 대기 제거. 15초 규칙은 바꿀 옵션이 없어 안내 |
| é가 든 텍스트 붙여넣기가 통째로 사라짐 | x11vnc는 받은 바이트를 UTF-8 요청에도 그대로 줌. 뷰어가 Latin-1(VNC 표준)로 보내면 GTK가 잘못된 UTF-8로 보고 버림 | x11vnc | 클립보드 브리지(`tools/linux-env/clipbridge.c`): UTF-8이면 그대로, 아니면 Latin-1→UTF-8 변환 후 제공 |
| Linux에서 복사한 é가 Mac에서 `Ã©`로 깨짐 | GTK 4.14가 STRING 형식을 잘못 제공(UTF-8을 두 번 인코딩: `Châtelet ç` → `ChÃ¢telet Ã§`), x11vnc는 STRING만 요청 | GTK4 (X11 STRING) | 브리지가 Linux 앱의 복사본을 넘겨받아 STRING을 올바르게 제공(뷰어가 UTF-8을 쓰면 UTF-8) |
| œ, €, 한글 같은 Latin-1 밖 문자 | VNC 표준 클립보드는 Latin-1뿐, x11vnc는 확장(UTF-8) 미지원 | VNC 프로토콜 | 뷰어가 UTF-8로 보내면 통과(테스트 확인). Latin-1 뷰어면 Linux→Mac에서 `?`로 바뀜 — 화면 공유 앱이 어느 쪽인지는 재검수에서 확인 |
| (테스트 도구) 새 창의 첫 클릭 무시 | 창 관리자 없는 X에서 움직이지 않은 포인터 아래 새 창이 뜨면 GTK가 "들어옴" 이벤트를 받지 못함 | GTK4 + 창 관리자 없음. 실제 마우스는 움직이므로 사용자 영향 없음 | 테스트 클라이언트가 클릭 전에 포인터를 움직임 |

**해결할 수 없을 때의 대안 비교** (재검수에서 화면 공유 앱 제한으로 판명될 경우; 아래는 모두 사용자 승인 필요):

| 대안 | 내용 | 장점 | 단점 |
|---|---|---|---|
| TigerVNC 서버(Xvnc) | x11vnc 대신 Ubuntu 패키지 (추가 다운로드 수 MB 예상, 미측정) | 확장 클립보드(UTF-8), 활발한 유지보수 | 화면 공유 앱 쪽 제한이면 효과 없음 |
| Mac용 다른 VNC 뷰어 | TigerVNC Viewer 등 설치 | 키·클립보드 처리가 문서화됨 | Mac에 프로그램 설치 필요 |
| XQuartz (이미 설치됨 2.8.5) | 컨테이너 앱을 Mac의 X 서버에 직접 표시 | Mac 키보드 배치·클립보드 연동이 X 수준에서 처리, 추가 다운로드 없음 | XQuartz 네트워크 연결 허용 설정 변경 필요, X11 TCP 보안 설정 필요 |

## 9-2. 사용자 재검수와 조건부 승인 (2026-12-10)

| 항목 (5902, 사용자 Mac 키보드) | 결과 |
|---|---|
| 일반 영어 입력 | 성공 |
| é, ç, ü 직접 입력 | 성공 |
| ô 직접 입력 | 실패 또는 미확인 |
| 복사·붙여넣기 (Mac ↔ Linux) | 실패 또는 미확인 |

결정: Linux 개발 환경 **조건부 승인**. VNC 입력 추가 개발은 중단(사용자 지시). 5902를 기본 검수 포트로, 5901 비활성화, 키 기록·클립보드 로그 비활성화.

**미해결 사항과 구분:**
| 구분 | 내용 |
|---|---|
| VNC 경로의 제한 (이 환경에만 해당) | ô(Option+i 다음 o)와 Mac↔Linux 복사·붙여넣기는 자동 VNC 테스트에서는 통과하지만 화면 공유 앱 + 사용자 키보드로는 확인되지 않음. 화면 공유 앱이 보내는 키·클립보드 형식이 문서화되어 있지 않아 원인 미확정. Linux 앱 자체의 문제로 보지 않음 (같은 앱에 X 서버로 직접 넣은 ô, Ctrl+C/V는 통과) |
| 실제 Linux PC에서 검증할 항목 (미검증) | 실제 키보드 + 입력기(IBus 등)로 프랑스어 입력, GNOME 등 데스크톱의 시스템 클립보드, Wayland, 실제 GPU. 이 항목은 VNC 제한과 무관하게 실제 Linux PC가 필요 |
| 대안 (필요해질 때, 승인 필요) | TigerVNC 서버, 다른 Mac VNC 뷰어, XQuartz 직접 표시 (9-1절 표) |

## 9-3. Linux MVP 검수에서의 입력 결과 (2026-12-10, TASK 009-D)

사용자 검수 항목 "프랑스어 악센트 입력 및 복사·붙여넣기"가 **PASS**로 보고되었습니다. 9-2절의 미해결 사항은 이번 검수에서 통과한 것으로 기록합니다.

해석 범위 (확대 해석하지 않음):
- 사용자가 이번 검수에서 직접 해 본 입력과 복사·붙여넣기가 동작했다는 뜻입니다.
- 사용자가 개별 문자 목록을 보고하지 않았으므로, 9-2절의 ô를 포함해 **모든 악센트 문자를 하나씩 확인했다는 기록은 아닙니다**.
- 복사·붙여넣기도 방향(Mac→Linux, Linux→Mac, Linux 안)을 나눠 보고받지 않았으므로, **양방향 클립보드 전체가 검증되었다고 보지 않습니다**.
- 자동 검사(`test-linux.sh`)의 VNC 경유 악센트·양방향 클립보드 확인은 계속 유지합니다.

## 10. 미검증

- 문자별·방향별 사용자 확인 기록 (9-3절: 이번 검수는 항목 단위 PASS)
- 화면 공유 앱이 보내는 실제 키 이름과 클립보드 인코딩 (키 기록 제거로 확인하지 않음)
- 한글 입력 소스로 입력
- 실제 Linux PC·실제 GPU·Wayland, 창 관리자가 있는 데스크톱(GNOME 등)
- 접근성(at-spi2, 스크린 리더) — 이미지에 아직 없음
- arm64 Linux
