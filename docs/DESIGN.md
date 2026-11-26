# Métro Pocket — Design Specification v0.1

## 확정 방향
1990년대 초기 다마고치 감성, 독자적인 단순 픽셀 몬스터, LCD 그린, 귀엽고 직관적인 정보 중심 UI. 기존 캐릭터와 로고를 복제하지 않는다.

## 디자인 승인 게이트
Claude는 구현 확정 전에 아래 3가지 시안을 동일한 데모 데이터로 제작한다.
1. Physical Device: 크림색 외부 케이스와 LCD 화면.
2. Full LCD: 화면 전체를 레트로 디스플레이처럼 표현.
3. Modern Retro: 현대적인 레이아웃과 픽셀 그래픽 결합.
각 시안은 모바일/데스크톱 메인 화면, 색상, 장단점, 작은 하드웨어 화면 확장성을 제시한다. 가능하면 실행 가능한 네이티브 미리보기 또는 이미지로 제공하고 사용자의 선택을 기다린다.

## 임시 디자인 토큰
Shell #E5E3D7; LCD #B8C79B; Secondary #879E72; Pixel secondary #526B43; Primary #293C27.
간격 4/8/16/24 논리 단위. 과도한 그림자와 그라데이션 금지. 픽셀 이미지 확대 시 선명한 경계 유지.
제목/숫자는 픽셀 또는 디지털 폰트, 본문은 가독성 우선. 후보 Press Start 2P, Pixelify Sans: 라이선스 및 프랑스어 악센트 지원 검증 후 채택.

## 화면
- 설정: 인사 캐릭터, 집 주소, 출발지, 위치 사용, FR/EN, 저장.
- 메인: 남은 출발 시간 가장 크게, 캐릭터, 마지막 귀가 경로, 권장 출발 시각, 다음 교통편, 상세 이동, 데이터 상태.
- 상세: 출발지/목적지, 도보/교통편/환승, 예상 도착, 대체 경로(가능한 경우).
모바일은 세로 및 터치, 데스크톱은 창 크기에 따른 배치와 키보드 조작. 작은 화면에서도 정보가 잘리지 않도록 한다.

## 캐릭터
가칭 Mochi. 외형은 AI 위임. 2–4프레임 애니메이션 후보.
- IDLE: 30분 초과 — Tu as le temps ! / You have time!
- READY: 10~30분 — Prépare-toi ! / Get ready!
- RUN: 0~10분 미만 — Pars maintenant ! / Leave now!
- DEADLINE_PASSED: 권장 출발 마감 경과 — Vérifie ton trajet. / Check your route.
- MISSED: 실제 마지막 경로 이용 불가 확인 시에만 — Dernier trajet manqué. / Last ride missed.
- UNKNOWN: 데이터 부족/오류 시 시간 단정 금지.
시간 기준은 임시값이며 권장 출발 마감 기준이다. 색상만으로 상태를 전달하지 않는다.

## 검수
FR/EN, 글자 크기, 대비, 터치/키보드 접근성, 작은 창, 로딩/오류/오프라인/DEMO 표시를 검수한다. 디자인 선택과 변경 사유를 AI_WORKFLOW에 기록한다.
