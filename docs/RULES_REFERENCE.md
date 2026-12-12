# 공통 계산 규칙 기준 (TASK 011-B)

Swift(macOS·iOS), Kotlin(Android), C(Linux), C#(Windows) 4개 구현이 따르는 홈 상태 계산 규칙입니다.

**기준 구현:** [`scripts/reference-sweep.py`](../scripts/reference-sweep.py)
- Python 표준 라이브러리만 씁니다. 시간대는 `zoneinfo`(Europe/Paris)로 계산합니다.
- 어떤 앱 코드도 옮겨 오지 않고, 아래 규칙에서 직접 작성했습니다.
- 기준 구현의 출력이 [`shared/expected/sweep.txt`](../shared/expected/sweep.txt)이고, 4개 구현의 테스트가 이 파일과 줄 단위로 비교합니다.

## 비교 방법
- fixture 9개(`unknown`은 현재 시각이 없어 제외)마다 기준 시각 −60분부터 +90분까지 1분 간격으로 계산합니다. 모두 1,359줄입니다.
- 각 줄에 담는 값:
  - fixture, UTC 시각, 파리 시각
  - Mochi 상태, UNKNOWN 사유, 남은 분
  - 권장 출발(+1), 경로 출발, 도착(+1)
  - 다음 열차(시각/남은 분/탑승 가능/막차 여부)
  - +1 설명 표시 여부, 서비스 날짜
- 기준 파일을 바꾸려면 `python3 -I scripts/reference-sweep.py --out shared/expected/sweep.txt`로 다시 만들고, 바뀐 줄이 규칙 변경과 맞는지 검토합니다. 앱 결과를 기준 파일에 그대로 복사하지 않습니다.
- `python3 -I scripts/check-shared-resources.py`는 기준 파일과 기준 구현의 출력이 같은지 확인합니다.

## 규칙
| 항목 | 규칙 | 출처 |
|---|---|---|
| 시간대 | 모든 표시 시각은 Europe/Paris. 시간 차이는 절대 시각으로 계산(DST에도 1시간이 더해지거나 빠지지 않음) | DESIGN.md |
| 권장 출발 | 경로 출발 − 5분. 경로 출발에 첫 도보가 이미 들어 있으므로 도보를 다시 빼지 않음 | DESIGN.md |
| 남은 분 | 현재부터 권장 출발까지의 분(지나면 음수) | DESIGN.md |
| Mochi | 30분 초과 IDLE / 10~30분 READY / 0~9분 RUN / 권장 시각이 지났고 경로 출발 전이면 DEADLINE_PASSED / 경로 출발 뒤 MISSED(막차로 확인된 경우), 확인되지 않으면 UNKNOWN(`notLast`) | DESIGN.md, ARCHITECTURE.md |
| UNKNOWN | 데이터 상태가 ok가 아님(`noData`, `apiError`, `noRoute`, `locationDenied`) 또는 경로가 불가능함(`transferInvalid`: 구간이 시작보다 먼저 끝남, 다음 구간이 앞 구간 도착 전에 출발, 경로 시작·끝이 구간과 다름). 이때는 어떤 시각도 표시하지 않음 | ARCHITECTURE.md |
| 다음 열차 탑승 가능 | 여유 = 남은 분 − 역까지 도보. 2분 이상 catchable, 0~1분 tight, 0분 미만 tooLate | DESIGN.md |
| +1 | 표시 시각의 파리 날짜가 현재의 파리 날짜보다 뒤이면 붙임 | DESIGN.md |
| 서비스 날짜 | 04:00 전 시각은 전날 서비스로 봄 | ARCHITECTURE.md |

## 명세에 없던 경계 규칙 (2026-12-12 결정)
기준 구현을 작성할 때 문서만으로는 정할 수 없는 경계가 3개 있었습니다. 아래처럼 디자인 의도에 맞춰 정했고, 4개 구현 모두 이미 이렇게 동작합니다.

1. **경로 출발 시각과 현재가 정확히 같을 때:** MISSED가 아니라 DEADLINE_PASSED입니다.
   - 이유: 그 순간에는 아직 출발할 수 있습니다. DESIGN.md의 "막차가 아직 가능할 수 있음"이 이 상황입니다.
2. **다음 열차가 바로 지금 출발할 때(0분):** 다음 열차 목록에 넣지 않습니다. 현재보다 뒤에 출발하는 열차만 넣습니다.
   - 이유: 지금 출발하는 열차는 탈 수 없으므로, 그다음 열차를 보여 주는 것이 사용자에게 의미가 있습니다.
3. **MISSED일 때:** 남은 분, 권장 출발, 다음 열차를 표시하지 않습니다. 경로 출발과 도착은 경로 카드에 계속 표시합니다.
   - 이유: 승인된 MISSED 화면은 카운트다운 자리에 "--"를 보여 줍니다(Concept D).
