# Métro Pocket — 디자인 시안 검수 (TASK 004)

작성일: 2026-11-26. **PO 결정: Concept D — Retro Pocket. 최종 승인 상태: Approved (2026-11-27, TASK 005-B).** A·B·C는 비교용으로 보존한다.

이 HTML 프로토타입은 디자인 검증용이다. 최종 앱은 5개 플랫폼에서 각각 네이티브로 구현한다.
모든 교통 정보는 **DEMO(가상 데이터)** 이다. 역 이름은 실제 지명이지만 시각, 운행, 막차 정보는 지어낸 값이다.

## 실행 방법
- 브라우저로 `design/index.html`을 연다. Finder에서 더블클릭하거나, 터미널에서 `open design/index.html`을 실행한다.
- 비교 화면 상단 컨트롤로 **화면(홈 / 경로 상세 / 설정)**, **몬스터 상태 6종**, **FR/EN**, **모바일 390 / 데스크톱 1280** 크기를 세 시안에 동시에 적용할 수 있다.
- 각 시안의 "전체 화면으로 열기"를 누르면 시안 단독 페이지가 열린다. 상단 검수 툴바에서 같은 조작을 할 수 있다.
- 폰트(Pixelify Sans, Press Start 2P)는 Google Fonts에서 불러오므로 인터넷이 필요하다. 연결이 없으면 monospace로 대체된다.

## DEMO 시나리오 (모든 시안 공통)
- 출발: 현재 위치(Place d'Italie 근처). 도착: 집(Vincennes, 가상 주소 "12 rue de l'Exemple").
- 마지막 귀가 경로:
  1. 도보 3분
  2. M6 (Place d'Italie → Nation, 00:15–00:30)
  3. 환승 7분 (도보 4분 + 대기 3분)
  4. RER A (Nation → Vincennes, 00:37–00:40)
  5. 도보 6분
  - 도착 00:46
- 마지막 경로 출발 00:12, 권장 출발 00:07 (안전 여유 5분).
- 상태마다 "현재 시각"을 다르게 둔다: IDLE 23:30, READY 23:49, RUN 00:01, DEADLINE_PASSED 00:09, MISSED 00:17, UNKNOWN (시각 없음).
- 자정을 넘는 계산(23:49 → 00:07 = 18분)을 시연한다.

## 픽셀 몬스터 Mochi (오리지널)
- 16×14 픽셀의 둥근 몸, 새싹 안테나, 배의 "티켓" 패치, 볼 터치. 코드로 생성하는 픽셀 그리드이며, 외부 이미지나 기존 캐릭터를 쓰지 않았다.
- 상태마다 2프레임 애니메이션이 있다. `prefers-reduced-motion` 설정을 켜면 움직이지 않는다.

| 상태 | 표현 | 문구 (FR / EN) |
|---|---|---|
| IDLE | 웃는 얼굴, 눈 깜빡임, 천천히 숨쉬기 | Tu as le temps ! / You have time! |
| READY | 큰 눈, 한 팔 들고 깡충 | Prépare-toi ! / Get ready! |
| RUN | 찡그린 눈, 벌린 입, 땀방울, 속도선, 발 교차 | Pars maintenant ! / Leave now! |
| DEADLINE_PASSED | 걱정 눈썹, 물결 입, 시계 아이콘 | Vérifie ton trajet. / Check your route. |
| MISSED | 처진 안테나, 슬픈 눈, 눈물 | Dernier trajet manqué. / Last ride missed. |
| UNKNOWN | 점 눈, 물음표, 볼 터치 없음 | Horaires inconnus. / Times unknown. |

- **DEADLINE_PASSED와 MISSED는 다른 상태다.**
  - 권장 출발 시각이 지나도 "Le dernier trajet est peut-être encore possible / may still be possible"로 안내하고, 막차를 놓쳤다고 표시하지 않는다.
  - MISSED는 실제 마지막 경로를 이용할 수 없다고 확인된 경우에만 쓴다.
- **UNKNOWN에서는 어떤 시각도 단정하지 않는다** (`--`, `--:--`로 표시).
- 상태는 색이 아니라 표정, 동작, 소품, 문구로 구분한다.

## 시안별 특징

### A · Physical Tamagotchi
- 크림색 달걀형 기기, 키링 고리, 어두운 베젤 안의 LCD, 물리 버튼 3개(A ◀ / B OK / C ▶). 셸에 DEMO 스티커.
- 조작:
  - A / C: 이전 / 다음 화면
  - B: 홈 → 경로, 경로 → 홈, 설정에서 FR/EN 전환
  - 키보드: ← / Enter / →
- LCD 상단 아이콘 줄(집 / 경로 / 톱니)로 현재 화면을 표시한다. 정보는 핵심 숫자 + 2줄로 압축한다.
- 설정에서 주소는 기기에서 입력하지 않는다. "app compagnon(동반 앱)"에서 입력하도록 안내한다. 실제 하드웨어 제약을 반영한 설계다.
- **장점:**
  - 하드웨어 키링으로 거의 그대로 옮길 수 있다. 버튼 3개와 작은 단색 LCD 화면 구조다.
  - 콘셉트가 가장 독창적이다.
- **단점:**
  - 정보량이 적고 글자가 작다.
  - 경로 상세는 6줄 요약만 보여준다.
  - 데스크톱에서는 기기 그림이 가운데에 놓이는 장식적 화면이 된다.

### B · Full LCD
- 화면 전체가 LCD 배경(옅은 픽셀 격자)이다.
  - 상단: 반전 상태바(시각, DEMO)
  - 가운데: 말풍선과 큰 몬스터(220px), Press Start 2P로 쓴 큰 숫자
  - 하단: 게임기식 메뉴(▶ 선택 표시, 반전)
- 홈 정보는 "이름 ……… 값" 점선 리더 형식이다. 경로는 픽셀 타임라인(채운 사각형 = 탑승, 빈 사각형 = 도보/환승)으로 보여준다.
- 설정은 픽셀 테두리 필드셋, 사각형 라디오 버튼, 반전 버튼으로 구성한다.
- 데스크톱(≥900px)은 몬스터와 정보가 2단으로 놓인다. 키보드 ← → 로 메뉴를 이동한다.
- **장점:**
  - 캐릭터 존재감과 몰입감이 가장 크다.
  - 2색이라 단색 LCD나 OLED 하드웨어, 스마트워치, 위젯으로 확장하기 좋다.
- **단점:**
  - 픽셀 폰트 비중이 커서 긴 역 이름과 문장의 가독성이 떨어진다.
  - 녹색 위주의 저대비 화면이라 실외에서 보기 어려울 수 있다(실기기 확인 필요).
  - 플랫폼 표준 UI와 차이가 크다.

### C · Modern Retro
- Shell 배경 위에 Paper 카드를 놓는다.
  - LCD 히어로 카드: 몬스터, 상태 칩, 남은 시간, 권장 출발
  - 마지막 경로 카드: 노선 칩, 출발→도착 시각, "Voir le trajet" 버튼
  - 다음 교통편 카드
  - 출처 줄 (DEMO 칩)
- 경로는 원형 아이콘 타임라인이고, 환승 구간을 강조 박스로 보여준다.
- 설정은 표준 입력창, 위치 스위치, FR/EN 세그먼트, 저장 버튼으로 구성한다.
- 모바일은 하단 탭바, 데스크톱(≥900px)은 좌측 사이드바와 2단 카드다.
- 제목과 숫자는 픽셀 폰트, 본문은 시스템 폰트를 쓴다.
- **장점:**
  - 가독성과 일상 사용성이 가장 좋고, 보여주는 정보도 가장 많다.
  - SwiftUI, Compose, WinUI, GTK의 표준 컴포넌트와 잘 맞아 5개 네이티브 구현 부담이 가장 적다.
- **단점:**
  - 레트로 개성이 셋 중 가장 약하다.
  - 소형 하드웨어 화면으로 그대로 옮길 수 없어서 별도 설계가 필요하다.

## 모바일 앱 vs 하드웨어 확장 비교

| 기준 | A | B | C |
|---|---|---|---|
| 모바일 앱 | 보통 | 좋음 | 매우 좋음 |
| 데스크톱 앱 | 보통 | 좋음 | 매우 좋음 |
| 소형 하드웨어 (128×64~240×200 LCD, 버튼 3개) | 매우 좋음 | 좋음 | 낮음 |
| 5개 네이티브 구현 부담 | 중간 (셸 그래픽 직접 구현) | 낮음~중간 | 낮음 |
| 정보 밀도 / 가독성 | 낮음 / 보통 | 중간 / 보통 | 높음 / 좋음 |

참고 의견 (결정은 PO): 앱은 **C**로 하되 히어로 영역에 **B**의 LCD 표현을 쓰고, 후속 하드웨어와 위젯은 **A**의 3버튼 정보 구조를 따르는 조합도 가능하다.

## 색상 팔레트
- 기본 5색은 DESIGN.md를 그대로 따른다: Shell `#E5E3D7`, LCD `#B8C79B`, LCD Secondary `#879E72`, Pixel Secondary `#526B43`, Pixel Primary `#293C27`.
- 보조 색상 제안과 이유:

| 이름 | 값 | 이유 |
|---|---|---|
| Shell dark | `#C9C6B4` | 셸 테두리, 카드 구분선, 꺼진 스위치. 그림자 없이 입체감과 경계를 만들기 위해 |
| Shell ink | `#5E5B4C` | 셸 위에 인쇄된 글자(브랜드, 버튼 라벨). Primary보다 부드러운 인쇄 느낌 |
| LCD highlight | `#CBD8AF` | 몬스터 몸 채우기, 입력창, 상세 강조 박스. LCD 배경과 구분되는 밝은 면 |
| Paper | `#F4F2E8` | C 시안 카드 배경. 긴 텍스트 가독성 |
| Alert | `#8A3B2E` | DEMO 스티커, 포커스 테두리. 항상 텍스트나 모양과 함께 쓰고 색만으로 의미를 전달하지 않음 |

- 그라데이션과 그림자는 쓰지 않았다. B의 픽셀 격자는 4px 간격의 5% 불투명도 선이다.

## 검수 결과 (실제 실행)
- 브라우저 렌더링: Google Chrome headless로 3개 시안 × 3개 화면, 모바일 390×844와 데스크톱 1280×800을 렌더링하고 스크린샷 19장을 저장했다(`screenshots/`).
  - 실제 데스크톱 Chrome 창에서의 수동 확인은 사용자 검수에 맡긴다.
- 자동 상호작용 테스트: `sh design/tests/run.sh` 실행 결과 **73 PASS / 0 FAIL**.
  - 버튼과 키보드로 화면 전환
  - FR/EN 전환
  - 위치 스위치와 수동 입력
  - 저장 피드백
  - UNKNOWN에서 시각을 표시하지 않음
  - DEADLINE_PASSED에서 "막차 놓침"이라고 쓰지 않음
  - 27개 조합에서 DEMO 표시와 가로 넘침 없음(390px)
- 검수 중 발견하고 고친 문제:
  1. Pixelify Sans의 "fi" 합자 때문에 "fictives"가 "Actives"처럼 보임 → 합자 끔
  2. C 경로 상세에서 노선 칩 글자색이 배경색과 같아 안 보임 → 수정
  3. 몬스터 배 패치가 입 바로 아래에 있어 혀처럼 보임 → 한 줄 내리고 빈칸 없이 채움
  4. DEMO 칩이 좁은 폭에서 "DE/MO"로 줄바꿈됨 → 줄바꿈 금지
  5. 그 수정 때문에 C의 MISSED 상태 문구가 390px 밖으로 넘침 → 상태 문구는 줄바꿈 허용으로 되돌림 (테스트로 발견)
  6. A 단축 문구를 단어 잘라내기로 만들어 영어에서 "Estimated"처럼 어색함 → 전용 짧은 문구 키 추가
  7. A, B 키보드 처리에서 `e.target.matches` 오류 가능성 → 방어 코드 추가
- 남은 검수 포인트 (사용자 확인 요청):
  - 작은 크기의 Pixelify Sans에서 B와 8, C와 O 구분이 어렵다. A 버튼 라벨은 본문 폰트로 바꿨다. 다른 곳에도 적용할지 결정이 필요하다.
  - A의 LCD 본문은 12px로, 휴대폰에서 작게 느껴질 수 있다.
  - 명암비(WCAG 공식으로 계산):
    - Primary on LCD 6.6:1 (AA 통과)
    - Primary on Shell 9.2:1
    - Primary on LCD highlight 7.9:1
    - Pixel Secondary on Paper 5.3:1
    - 흰색 on Alert 7.7:1
    - **Pixel Secondary `#526B43` on LCD는 3.3:1로 일반 텍스트 기준(4.5:1) 미달**이라 장식선과 큰 그래픽에만 쓴다.
    - 실외 LCD 느낌의 체감 가독성은 실기기에서 확인이 필요하다.
  - 폰트 라이선스: Pixelify Sans와 Press Start 2P는 Google Fonts에서 SIL OFL로 배포되는 것으로 알고 있으나, 원문은 아직 확인하지 않았다. 프랑스어 악센트(é, è, à, ’)는 스크린샷에서 정상 렌더링을 확인했다.

## 스크린샷 목록 (`design/screenshots/`)
- `concept-{a,b,c}-{home,route,settings}-mobile-fr.png`: 9장, READY 상태
- `concept-{a,b,c}-home-desktop-fr.png`: 3장
- `concept-{a,b,c}-home-mobile-en-deadline.png`: 3장, 영어, DEADLINE_PASSED
- `concept-b-home-mobile-fr-unknown.png`, `concept-c-home-mobile-fr-missed.png`, `concept-a-route-mobile-en-missed.png`
- `index-desktop.png`: 비교 페이지 전체


---

# Concept D — Retro Pocket (TASK 005)

## 기존 시안과 달라진 점
- A, B, C를 나열하지 않고 **하나의 정보 흐름**으로 통합했다.
  - 홈 상단: 크림색 기기 안의 녹색 LCD(A+B)에서 Mochi, 말풍선, 픽셀 카운트다운, "Pars avant 00:07"을 보여준다
  - 홈 하단: 카드(C)에서 마지막 경로와 다음 교통편을 보여준다
- **3초 안에 읽기:** 가장 큰 요소는 남은 시간 숫자(Press Start 2P, 모바일 40px, 데스크톱 60px)다. 바로 아래에 권장 출발 시각이 있다.
- **시각 혼동 방지:** "Pars avant"(권장 출발, 안전 여유 5분 포함), "Départ du trajet"(경로 출발 00:12), "Dernier M6"(마지막 탑승 00:15), "Arrivée"(도착 00:46)를 각각 다른 라벨로 표시한다.
- **자정 이후 표시:** 현재 시각이 자정 전이면 00:xx 시각에 `+1`을 붙인다. 경로 화면에는 설명 문구가 있다.
- **다음 교통편 카드:**
  - 남은 분, 역까지 도보 3분, 탑승 가능 여부 배지("Attrapable" / "Trop juste")
  - 점선과 정류장 4개로 그린 픽셀 선로 위를 픽셀 열차가 움직인다
  - "Position du train simulée · DEMO" 표시를 항상 붙인다
- **경로 상세:** 텍스트 목록 대신 아이콘 타임라인(11행)으로 바꿨다.
  - 노드: 현재 위치, 출발역, 환승역, 도착역, 집
  - 구간: 도보, M6, 환승(도보 + 대기), RER A, 도보
  - 요약: 경로 출발, 도착, 총 34분, 환승 1회, 도보 13분
- **설정:** 기능이 실제로 연결되지 않았다는 사실을 화면에 그대로 적었다.
  - 주소 검색 버튼은 비활성화하고 "non connectée (DEMO)"로 표시
  - "위치 권한은 이 프로토타입에서 요청하지 않음"
  - "API PRIM : non connectée", 데이터 출처 DEMO
  - 주소는 가상 값("12 rue de l’Exemple")
- **작은 글자 혼동(B↔8, C↔O) 해결:** 픽셀 폰트는 로고, 숫자, 말풍선, 17px 이상의 카드 제목에만 쓴다. 작은 라벨, 역 이름, 칩, 탭, 설정은 모두 시스템 폰트다(자동 테스트로 확인).
- **폰트 오프라인화:** Google Fonts 호출을 없애고 `assets/fonts/`의 로컬 TTF를 쓴다. A·B·C도 같은 공통 CSS를 쓰므로 함께 오프라인으로 바뀌었다. 디자인은 바뀌지 않았다.

## 화면과 기능 (concept-d.html)
- 화면: 홈 / 경로 상세 / 설정. 모바일은 하단 탭과 설정 버튼, 데스크톱은 상단 탭과 Compact 버튼으로 이동한다.
- 보기 전환(상단 검수 툴바): 모바일 320 / 390 / 430, 데스크톱 800 / 1280, Compact, 하드웨어 128×64. 배치는 CSS 컨테이너 쿼리로 미리보기 틀의 너비에 반응한다.
- FR/EN 전환, Mochi 6개 상태 전환, 2프레임 픽셀 애니메이션, Mock 열차 이동 애니메이션(`prefers-reduced-motion`이면 정지).
- Compact Mode: 280px 미니 창. Mochi, 남은 시간, 권장 출발, 다음 M6, "Agrandir" 버튼.
- 하드웨어 참고안: 128×64 2색 화면(Press Start 2P 8px를 실제 크기로 렌더링 후 2.5배 확대), 버튼 A / B / C.
- `index.html`: D를 맨 위에 "선택됨 · Pending Review"로 추가했다. 크기 컨트롤에 Compact(D)를 넣었고, Mochi v2 갤러리도 추가했다.

## Mochi v2
같은 16×14 몸체, 새싹 안테나, 배 티켓 패치, 볼 터치를 유지했다. 상태별 교통 소품과 자세를 더했다.

| 상태 | 자세와 표정 | 소품 | 말풍선 (FR / EN) |
|---|---|---|---|
| IDLE | 편한 눈, 미소, 천천히 숨쉬기 | 김이 나는 컵 | Tu as le temps ! / You have time! |
| READY | 큰 눈, 한 팔 들고 깡충 | 교통카드(들고 있음), 발밑 가방 | Prépare-toi ! / Get ready! |
| RUN | 찡그린 눈, 벌린 입, 발 교차 | 등에 멘 배낭, 속도선, 땀방울 | Pars maintenant ! / Leave now! |
| DEADLINE_PASSED | 시계 쪽을 보는 걱정 눈썹, 물결 입 | 손목시계(바늘 움직임), 느낌표 | Vérifie ton trajet. / Check your route. |
| MISSED | 처진 안테나, 슬픈 눈, 눈물 | 바닥에 떨어진 교통카드 | Dernier trajet manqué. / Last ride missed. |
| UNKNOWN | 위를 보는 점 눈, 볼 터치 없음 | 늘어나는 기다림 점(.. → ...) | J’attends les infos… / Waiting for info… |

- 상태는 Mock 데이터에서 계산한다(`deriveState`). 그래서 카운트다운과 상태가 어긋날 수 없다.
  - 남은 시간 30분 초과: IDLE
  - 10~30분: READY
  - 0~10분 미만: RUN
  - 권장 시각은 지났지만 경로 출발 전: DEADLINE_PASSED
  - 경로 출발 시각이 지남: MISSED
  - 데이터 없음: UNKNOWN
- DEADLINE_PASSED는 "막차는 아직 가능할 수 있음"으로 안내하고 "놓침"이라고 쓰지 않는다. MISSED에서만 "manqué"를 쓰고 열차 애니메이션을 숨긴다.

## Mock 데이터 검증
- 구간이 끊김 없이 이어진다: 12→15→30→37→40→46.
- 구간 합(3 + 15 + 7 + 3 + 6) = 34분 = 도착 − 출발.
- 권장 출발 = 경로 출발 − 5분 = 00:07. 23:49 → 00:07 = 18분(자정 넘김).
- 도보 합계 13분 = 3 + 4(환승) + 6.

## Concept D 검수 결과 (실제 실행)
- 자동 테스트: `sh design/tests/run.sh` → **329 PASS / 0 FAIL** (기존 A·B·C 73개 + D 256개).
  - **네트워크를 완전히 차단**(`--host-resolver-rules`)한 상태에서 실행했으므로 오프라인 동작을 증명한다.
- D 테스트 범위:
  - 데이터 일관성, 6개 상태 계산, 자정 `+1`
  - 권장 출발과 마지막 탑승 라벨 분리
  - 폰트 사용 규칙(픽셀 폰트와 본문 폰트의 계산된 font-family 확인), 로컬 폰트 로드
  - 탭, 설정 버튼, Compact, 펼치기 전환
  - 설정의 "연결되지 않음" 표시, 위치 스위치, 저장 피드백
  - DEADLINE과 MISSED 구분, UNKNOWN에서 시간 표시 없음
  - 5개 너비(320, 390, 430, 800, 1280) × 3개 화면 × 상태 및 언어 조합에서 DEMO 표시, 가로 넘침 없음, 글자 잘림 없음, 내비게이션 존재
- 테스트 중 발견하고 고친 문제:
  1. 미리보기 틀의 `data-view` 속성이 버튼 클릭 처리와 충돌해서, 위치 스위치와 저장 버튼이 작동하지 않음 → 속성 이름을 바꿈 (자동 테스트가 발견)
  2. 320px에서 시계가 두 줄로 나뉨 → 줄바꿈 금지, 크기 축소
  3. 320px에서 말풍선이 LCD의 DEMO 배지와 겹침 → LCD 위쪽 여백 추가
  4. 설정의 주소 입력창이 검색 버튼 때문에 잘림 → 버튼을 다음 줄로
  5. 390px에서 하단 탭이 화면 밖으로 밀림 → 여백 축소
  6. 데스크톱 경로 띠에서 짧은 구간 라벨이 잘림 → 최소 너비 지정
  7. index의 Mochi v2 갤러리가 `file://` 보안 제한에 걸리는 방식이었음 → `mochi-v2.js` 모듈로 분리
  8. 스크린샷 1장이 촬영 중 일부만 그려짐 → 다시 촬영함(레이아웃 문제 아님)
- 색상 대비: TASK 004 계산값과 같다. D에서 LCD 위의 작은 텍스트는 Primary(6.6:1)만 쓴다.
- **테스트하지 못한 항목:**
  - 실제 데스크톱 Chrome·Safari 창에서의 수동 조작
  - 실제 휴대폰에서의 터치와 체감 가독성
  - 스크린 리더 낭독
  - Windows·Linux의 폰트 렌더링
  - 실제 API 데이터(PRIM 보류)
  - Compact Mode와 하드웨어 참고안의 실제 구현 가능성

## 스크린샷 (Concept D)
- `concept-d-mobile-home.png`, `concept-d-mobile-route.png`, `concept-d-mobile-settings.png` (390×844)
- `concept-d-desktop.png` (1280×800), `concept-d-desktop-800.png`, `concept-d-desktop-route.png`
- `concept-d-compact.png`, `concept-d-hardware.png`, `concept-d-character-states.png` (6개 상태 × 2프레임)
- `concept-d-mobile-320-en-deadline.png`, `concept-d-mobile-430-missed.png`, `concept-d-mobile-unknown.png`


---

# TASK 005-B 최종 보완 (2026-11-27) → Approved
- **탑승 가능 판단에 별도 여유를 둠:**
  - 다음 열차 배지는 "여유 = 열차까지 남은 분 − 역까지 도보 분"으로 판단한다
  - 여유 2분 이상: Attrapable/Catchable
  - 0~1분: Juste/Tight (도보 시간과 열차 시간이 같은 경우 포함)
  - 0분 미만: Trop tard/Too late
  - 이 2분 여유는 권장 출발용 5분 여유와 따로 정의한다(`CATCH_MARGIN`과 `MARGIN`)
  - 카드에 규칙 설명 한 줄을 붙였다. "Juste" 배지는 점선 테두리로 구분한다(색에만 의존하지 않음)
  - 이전 버전에서는 IDLE 시나리오의 "3분 후 열차 / 도보 3분"이 Attrapable로 표시되었다 → 이제 **Juste**로 표시한다
- **`+1` 설명:** 홈의 마지막 경로 카드에 "+1 = le lendemain (après minuit) / next day (after midnight)"를 추가했다. 경로 화면 설명과 툴팁은 그대로 유지한다.
- **하드웨어 참고안 EN 수정:** EN 모드의 "AV"를 "BY"로, "FIN"을 "END"로 바꿨다(FR은 AV / FIN 유지).
- **보완 중 발견하고 고친 문제:**
  - 문구가 늘어 390px에서 하단 탭이 화면 밖으로 밀렸다. 원인은 미리보기 틀의 `overflow-x: auto`가 sticky 고정을 깨뜨린 것 → 넓은 데스크톱 미리보기에만 적용하도록 수정
  - 하단 탭이 실제 화면 안에 보이는지 검사하는 테스트를 추가했다(320 / 390 / 430)
- **테스트:** `sh design/tests/run.sh` → **343 PASS / 0 FAIL** (기존 329 + 추가 14, 네트워크 차단 상태)
  - 첫 실행 1 FAIL: 테스트가 규칙 설명 문구 안의 "Attrapable" 단어를 잡은 것 → 배지 글자만 검사하도록 수정
- 디자인, 색상, 배치, LCD, Mochi, Compact, 하드웨어 참고안은 그대로 유지했다.
