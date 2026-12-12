# Linux 네이티브 MVP (TASK 009-C)

상태: **Linux DEMO MVP 최종 승인 (2026-12-10, TASK 009-D)** — 사용자 VNC 검수 12/12 PASS, 추가 피드백 없음. Issue #25 Done. (8절)

Linux 앱은 공통 웹뷰 없이 **C11 + GTK 4 + json-glib + CMake**로 만든 네이티브 앱입니다. macOS·iOS·Android와 같은 `shared/` 데이터(fixture, 번역, 디자인 토큰)와 같은 규칙을 씁니다. 교통 데이터는 **DEMO(가상)** 이며, 모든 화면에 DEMO 표시가 있습니다.

## 1. 실행과 검수 방법

```sh
sh scripts/linux-env.sh run                      # Docker → 컨테이너 → apps/linux 빌드 → 앱 창 → VNC 안내
sh scripts/linux-env.sh restart-app --scenario=RUN --lang=en   # 옵션을 바꿔 앱만 다시 실행
sh scripts/linux-env.sh restart-app --size=400x800             # 좁은 창(단일 열 + 하단 탭)
sh scripts/linux-env.sh restart-app --size=1280x800            # 넓은 창(카드 2열 + 전체 경로 띠)
sh scripts/linux-env.sh vnc                      # VNC 비밀번호를 Mac 클립보드에 복사 (출력하지 않음)
sh scripts/test-linux-app.sh                     # MVP 자동 검증 109개 (약 9분), 끝나면 앱을 검수용으로 다시 실행
```

화면 보기: macOS 화면 공유 앱 → `vnc://localhost:5902` → 비밀번호 붙여넣기.
가상 화면에는 창 관리자가 없어 창 크기를 마우스로 바꿀 수 없습니다. 크기는 `--size=가로x세로`로 다시 실행합니다. 앱 종료: **Ctrl+Q**.

앱 옵션 (`metro-pocket --help`):

| 옵션 | 의미 |
|---|---|
| `--scenario=ID` | DEMO 시나리오 14개 중 하나 (IDLE, READY, RUN, DEADLINE_PASSED, MISSED, UNKNOWN, after-midnight, dst-spring, dst-autumn, transfer-fail, no-route, permission-denied, api-error, stale-data). 기본 READY |
| `--lang=fr\|en` | 이번 실행에서만 언어 지정 (저장하지 않음) |
| `--screen=home\|route\|settings` | 시작 화면 |
| `--pause` | DEMO 시계 정지 상태로 시작 |
| `--reset` | 저장된 설정 초기화 후 시작 |
| `--size=WxH` | 창 크기 (320x400 ~ 4000x4000) |
| `--no-animation` | 애니메이션 끔 (시스템 "애니메이션 끄기"와 같은 결과) |
| `--data-dir=DIR`, `--settings=FILE` | 데이터 폴더·설정 파일 경로 (테스트 격리용) |

실패 시 `ERROR: …` 한 줄과 종료 코드: 잘못된 옵션·시나리오는 2, 데이터 폴더·폰트·번역 파일 문제는 1.

### 사용자 검수 항목 (제안)
1. 홈: Mochi 애니메이션, 말풍선, 카운트다운(분 단위로 감소), "Pars avant 00:07+1", 마지막 경로 카드, 다음 열차 카드(배지, 시뮬레이션 선로 위 열차 움직임), DEMO 표시
2. "Trajet" 탭: 요약(출발·도착·총 34분·환승·도보·권장 출발)과 타임라인, `+1` 설명
3. "Réglages" 탭: FR/EN 전환(즉시 적용), 주소 입력 → "Enregistrer" → Ctrl+Q 후 `restart-app`으로 다시 실행해 주소가 남아 있는지, "Recherche indisponible"과 위치·PRIM 미연결 안내
4. Outils de démo: 시나리오 변경(예: MISSED, UNKNOWN), 시계 일시정지/재개, 시나리오 시각으로 되돌리기
5. 창 크기: `restart-app --size=400x800`(좁은 창), `--size=1280x800`(넓은 창)

검수에는 가상 주소만 입력해 주세요.

설정 유지 범위 (두 경우를 구분합니다):
| 경우 | 설정(주소·언어) 유지 | 근거 |
|---|---|---|
| 앱만 종료 후 다시 실행 (Ctrl+Q → `restart-app`, 또는 앱 재시작) | **유지됨** | 자동 검사(주소 저장 → 재실행 → 복원)와 사용자 검수 항목 "앱 종료 후 재실행 시 주소 유지" PASS |
| 컨테이너 종료·Docker 재시작·Mac 재부팅 후 | **유지되지 않음 (설계상)** | 설정 파일은 컨테이너 안 `~/.config/metro-pocket/settings.ini`(0600)에만 있고, 컨테이너는 `--rm`이며 볼륨을 쓰지 않습니다. 개인정보가 Mac에 남지 않도록 한 선택입니다 |
| 실제 Linux PC에 설치한 경우 | 유지될 것으로 예상 (`$XDG_CONFIG_HOME`), **미검증** | 실제 Linux PC 검증과 패키징이 아직 없음 |

## 2. 구조

```
apps/linux/
├── CMakeLists.txt        core 정적 라이브러리, 앱 metro-pocket, 테스트 test-core (ctest 3회: 파리 / 뉴욕 / 서울 시간대)
├── core/                 로직 (GLib + json-glib), Android :core 모듈을 그대로 옮김
│   ├── mp_core.h         API
│   ├── mp_json.c         RFC 8259 엄격 검사 → json-glib 파싱, 파일 크기(4 MiB)·UTF-8 제한
│   ├── mp_time.c         Europe/Paris(서머타임 포함), 서비스 날짜, +1 판단
│   ├── mp_model.c        fixture 디코더 (실패 시 일부만 만든 객체도 모두 해제)
│   ├── mp_rules.c        권장 출발(경로 출발 − 5분), 탑승 가능(도보 + 2분), Mochi 상태, 카운트다운, 타임라인
│   ├── mp_l10n.c         FR/EN 문자열 (shared/translations/strings.json)
│   ├── mp_settings.c     로컬 설정 (GKeyFile, 폴더 0700 / 파일 0600, 원자적 저장)
│   ├── mp_sprite.c       Mochi v2 픽셀·아이콘·디자인 토큰
│   └── mp_provider.c     DEMO 시나리오 14개, fixture 10개, PRIM은 보류(키를 읽지 않고 요청하지 않음)
├── app/                  GTK 4 화면 (main, app_state, widgets, home, route, settings_view, testlog, style.css)
└── tests/test_core.c     GLib g_test 56개 (독립 기준 sweep 비교 포함)
```

- 빌드 시 `shared/`의 fixture·번역·토큰과 폰트(OFL 라이선스 포함)를 `build/share/metro-pocket/`에 복사합니다. 앱은 그 폴더만 읽습니다.
- 색상은 CSS에 직접 쓰지 않고 공통 토큰에서 `@define-color`로 생성합니다.
- 폰트(Pixelify Sans, Press Start 2P)는 앱 프로세스에만 등록합니다(시스템 설치 없음).
- 네트워크 코드가 없습니다. 테스트가 소스 전체에서 네트워크 API 사용이 없음을 확인합니다.

## 3. 다른 플랫폼과 같은 결과인지

- **공통 fixture 10개 전부**: 스키마 확인, DEMO 디코드, 기준 시점 29개(Mochi 상태, 남은 분, 권장 출발, +1, 오래된 데이터, 다음 열차 분, 탑승 가능 배지)가 fixture에 적힌 기대값과 같음
- Mochi 픽셀: macOS 골든 파일(`mochi-v2-cells.json`)과 6상태 × 2프레임 셀 단위로 같음
- 번역 키·자리표시자, 디자인 토큰 값이 공통 파일과 같음
- 프로세스 시간대를 뉴욕·서울로 바꿔도 결과가 같음 (표시 시각은 항상 파리 기준)

## 4. 검증 결과 (2026-12-10)

| 항목 | 결과 |
|---|---|
| `sh scripts/test-linux-app.sh` | **94/94 PASS, exit 0 — 최종 코드로 연속 3회** (300 s, 297 s, 282 s). TASK 011-B에서 앱 안 클립보드 왕복(Ctrl+C → Ctrl+V) 검사를 더해 95/95 PASS. TASK 011-E에서 클릭 안정화, 음성 검사, 접근성 이름, 가짜 키 누출 검사를 더해 **109/109 PASS 연속 3회** |
| 코어 테스트 (ctest) | 56개 × 3개 시간대 통과, fixture 기준 시점 29개, 기준 sweep 1,359줄 일치 (TASK 011-B. 처음에는 55개) |
| ASan + UBSan + LeakSanitizer (코어) | 오류·누수 없음 (LeakSanitizer 실제 동작 확인) |
| Valgrind memcheck (코어) | 오류 없음, 확정 누수 없음 |
| ASan + UBSan (GUI 앱) | 화면 전환·시나리오·언어 클릭 8단계가 모두 실제로 반영되고 Ctrl+Q로 정상 종료, 오류 없음 |
| Valgrind (GUI 앱) | 클릭 3단계 반영, 종료 코드 0 (GTK 소프트웨어 렌더러) |
| 실패 처리 | 잘못된 옵션/시나리오 → exit 2, 데이터 폴더·폰트 없음 → exit 1, 모두 `ERROR:` |
| 화면 전환·언어 | 실제 X 클릭으로 홈↔경로↔설정, FR↔EN, 언어 즉시 저장 |
| 주소 저장·재실행 | 가상 주소 저장(파일 0600) → 재실행 후 복원. 테스트 로그에 주소 없음 |
| 카운트다운·애니메이션 | 61초 안에 1분 감소. Mochi는 1주기 이상 동안 정확히 2프레임. 선로 열차 이동. `--no-animation`이면 정지 |
| 창 크기 | 400 px 단일 열 + 하단 탭, 1000 px LCD │ 카드 + 상단 탭, 1280 px 카드 2열 + 경로 띠 |
| Cold / warm start | `run` 전체 6.6–6.8 s (컨테이너 시작 + 빌드 포함) / 1.2–1.6 s, 앱 창 표시만 0.7–1.0 s |
| 환경 회귀 `sh scripts/test-linux.sh` | 46/46 PASS (009-B 45개 + 검증 앱 빌드 1개) |
| CI 스크립트 (로컬 컨테이너) | `tools/linux-env/ci-app-check.sh` exit 0, 27 s |
| GitHub Actions | run 48648125074 (commit 66cf3ce) **success**: `mvp` 76 s(ctest 3/3, ASan/UBSan, GUI 확인), `gtk4-smoke` 113 s |
| 다른 플랫폼 회귀 | macOS `swift test` 78개 통과, iOS 시뮬레이터 빌드·실행 exit 0, Android core 65개(다시 실행) 통과 + 디버그 APK 빌드 |

스크린샷: `docs/evidence/linux/mvp-{narrow,regular,wide}-{home,route,settings}-{fr,en}.png`와 시나리오 RUN·MISSED·UNKNOWN·after-midnight. 모든 스크린샷은 설정을 초기화한 상태(주소 없음)에서 찍었습니다.

## 5. 문제와 해결

| 문제 | 원인 | 해결 |
|---|---|---|
| json-glib이 빈 문서와 `"\uZZZZ"`를 허용 | 라이브러리 동작 (009-B에서 측정) | json-glib 앞에 RFC 8259 엄격 검사기. 빈 입력, 잘못된/불완전 `\u`, `\u0000`, 짝 없는 서로게이트, 제어 문자, 깊이 64 초과를 거부 |
| `GStatBuf` 미정의 | `glib/gstdio.h` 누락 | include 추가 |
| 네트워크 금지 검사가 `g_signal_connect(`를 `connect(`로 오인 | 단순 문자열 검색 | 단어 경계가 있을 때만 위반으로 처리 (검사 범위는 그대로) |
| `GTK_ACCESSIBLE_PROPERTY_LIVE` 없음 | GTK 4.14에는 live region 속성이 없음 | 제거, 미검증 항목에 기록 |
| 카운트다운 단위 "min"이 두 줄로 나뉨, 큰 숫자가 붙어 보임 | 줄바꿈 허용 라벨, 픽셀 폰트 자간 | 단위 줄바꿈 끔, 자간 3–5 px |
| Mochi 애니메이션 검사 간헐 실패 | 스크린샷 1장(docker exec + 변환) ≈ 0.85 s ≈ Mochi 주기 0.9 s → 매번 같은 위상을 찍음(앨리어싱) | 컨테이너 안에서 0.13 s 간격 12장을 한 번에 촬영. **실제 촬영 시각으로 "간격 < 1프레임, 전체 > 1주기"를 함께 검사**하고 정확히 2프레임을 요구 (조건 강화) |
| 좁은 창 하단 탭 클릭 실패 | 테스트가 하단 탭(스크롤 영역 밖)을 "화면 아래"로 보고 계속 스크롤 | 앱 테스트 로그가 위젯마다 스크롤 영역 안/밖을 기록. 안에 있는 위젯만 스크롤 |
| 화면 재구성 후 위쪽 버튼 클릭 실패 | 앱이 스크롤 위치를 유지 → 버튼이 화면 위로 벗어남, 테스트는 아래로만 스크롤 | 위·아래 양방향 스크롤 |
| ASan 앱 검사가 클릭 실패를 놓침 | 이전 검사가 "종료·오류 없음"만 확인 | 클릭 8단계가 실제로 반영됐는지 각각 확인 (조건 강화) |
| Valgrind에서 클릭 위치가 틀림 (-14,0,28,0) | 위젯 위치 로그를 0.4 s 타이머로 기록 → 느린 환경에서 첫 배치 전에 기록 | 프레임이 실제로 그려진 뒤(frame clock after-paint)에만 기록 |
| Valgrind에서 설정 탭 클릭 손실 | Valgrind에서 화면 하나를 그리는 데 15–20 s. 그리기 전 클릭 | 테스트가 "상태 변경 + 화면이 그려짐"을 모두 기다린 뒤 다음 클릭 (조건 강화). Valgrind 실행은 GTK 소프트웨어 렌더러(OpenGL 에뮬레이션 Mesa llvmpipe는 Valgrind에서 매우 느리고 우리 코드가 아님), ASan 실행은 기본 렌더러 |
| 분이 바뀔 때 탭 클릭·키보드 초점이 사라질 수 있음 (실제 앱 결함) | 카운트다운이 바뀌면 상단 바까지 다시 만듦 | 상단 바·탭은 화면·배치·언어·DEMO 표시가 바뀔 때만 다시 만듦. 내용을 다시 만들 때 같은 이름의 위젯에 초점 복원. 회귀 검사 추가 |
| MISSED에서 LCD 열이 492 px로 넓어짐 | GTK가 경고 문구의 hexpand를 부모(LCD 기기)로 전달 | LCD 기기를 명시적으로 hexpand=FALSE. 검사 추가(≤ 360 px) |

## 6. 구현하지 않은 것 / 미검증

- **구현하지 않음 (범위 밖, 계속 미구현)**: PRIM API, GPS, 실제 주소 검색 (화면에 "미연결" 안내), Compact Mode(280 px 미니 창, DESIGN.md), Linux 패키징(앱 아이콘·`.desktop` 파일·Flatpak/deb), Windows
- **미검증**:
  - 실제 Linux PC(창 관리자, Wayland, HiDPI, 실제 GPU)에서의 실행. 검증은 Docker의 Xvfb(X11, 창 관리자 없음)에서만 했습니다
  - 창 크기를 마우스로 바꾸는 동작(창 관리자 없음). 크기별 배치는 시작 크기로만 검증
  - 스크린 리더(Orca)·at-spi 접근성 실사용. 접근 라벨은 코드에 넣었지만 GTK 4.14에는 live region이 없어 카운트다운 변경 알림은 확인하지 않음
  - 시스템 "애니메이션 끄기"(`gtk-enable-animations`) 설정 자체는 바꾸지 않았고, 같은 코드 경로를 `--no-animation`으로 검증
  - GUI 앱 전체의 누수 검사: GTK·fontconfig·Mesa가 종료 시까지 캐시를 유지해 LeakSanitizer를 끄고 실행. 누수 검사는 코어(앱 로직 전체)에서 ASan+LSan·Valgrind로 수행
  - 실제 메모리 할당 실패: GLib 정책상 `g_malloc` 실패는 즉시 중단(abort). 테스트는 메모리 제한(RLIMIT_AS) 하에서 깨끗하게 "failed to allocate"로 중단되는지만 확인
  - 문자별·방향별 입력 확인: 사용자 검수에서 "프랑스어 악센트 입력 및 복사·붙여넣기"는 PASS(8절)지만, 개별 문자(ô 포함) 전체와 양방향 클립보드 전체를 하나씩 확인한 기록은 아님
  - 컨테이너 종료 후 설정 유지(설계상 유지하지 않음), 실제 Linux PC에서의 설정 유지

## 7. 작업 시간과 자원

- 작업 시간: 2026-12-10 17:54(009-B 종료 commit) ~ 22:07, 약 4시간 10분 (사용자 중단 1회 포함)
- 추가 다운로드 0 MB (Docker 이미지·패키지 변경 없음, Android 빌드는 `--offline`)
- 컨테이너 메모리 46–53 MiB / 한도 3 GiB, CPU 유휴 시 0.4–8 %
- 앱 바이너리 352 KB, 빌드 폴더 2.5 MB, 스크린샷 19장 820 KB
- 코드: C 약 4,800줄(core·app·tests), CMake 77줄, CSS 104줄, 테스트 스크립트 360줄 + CI 87줄
- 기존 Docker 이미지·볼륨 삭제 없음 (이미지 10개·볼륨 7개 그대로)

## 8. 사용자 최종 검수 (2026-12-10, TASK 009-D)

결과: **12/12 PASS**, 추가 피드백 없음 → Linux DEMO MVP **최종 승인**.

| # | 항목 | 결과 |
|---|---|---|
| 1 | VNC 연결 및 Linux 앱 실행 | PASS |
| 2 | 홈 화면 디자인과 Mochi 애니메이션 | PASS |
| 3 | 카운트다운 및 열차 애니메이션 | PASS |
| 4 | Home / Trajet / Réglages 화면 전환 | PASS |
| 5 | FR / EN 언어 전환 | PASS |
| 6 | 가상 주소 입력 및 저장 | PASS |
| 7 | 앱 종료 후 재실행 시 주소 유지 | PASS |
| 8 | 주소 검색 및 GPS 미연결 안내 | PASS |
| 9 | DEMO 시나리오 변경 및 시계 일시정지 | PASS |
| 10 | 좁은 창에서 하단 탭 정상 작동 | PASS |
| 11 | 넓은 창에서 화면 배치 정상 작동 | PASS |
| 12 | 프랑스어 악센트 입력 및 복사·붙여넣기 | PASS |

해석 범위:
- 7번은 **앱 재실행** 시 유지입니다. 컨테이너 종료 후 유지는 설계상 하지 않습니다(1절 표).
- 12번은 사용자가 이번 검수에서 해 본 입력과 복사·붙여넣기가 동작했다는 뜻입니다. 009-B의 미해결 사항(ô, Mac↔Linux 복사·붙여넣기)은 "이번 검수에서 통과"로 기록하지만, 모든 악센트 문자와 양방향 클립보드 전체가 검증되었다고 보지 않습니다.
- 실제 Linux PC, Wayland, 실제 GPU, HiDPI, Orca, GUI 전체 메모리 누수 검사는 계속 **미검증**입니다(6절).
