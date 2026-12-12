# Métro Pocket — 교통 API 조사 (PRIM / Navitia)

조사일: 2026-11-26 (TASK 003).

> **2026-12-12 갱신 (TASK 012-A·B):**
> - 최신 접근 상태, 토큰 발급 절차, 쿼터, 지원 연락처: [PRIM_ACCESS.md](PRIM_ACCESS.md)
> - 연동 설계: [REALTIME_DATA_DESIGN.md](REALTIME_DATA_DESIGN.md)
> - 아래 내용 중 쿼터와 표기는 그 문서가 우선한다.
 **실제 API 요청은 아직 보내지 않았다.** API 키가 없기 때문이다.

신뢰도 표시:
- ✅ 확인: 공식 문서를 직접 읽음
- 🔎 검색 요약: 공식 페이지의 검색 결과 요약만 봄. 페이지 직접 열람은 실패
- ❓ 미확인: 근거 없음. 실제 요청이나 계정에서 확인 필요

> prim.iledefrance-mobilites.fr는 자동 페이지 읽기 요청에 **HTTP 403**을 돌려주었다. 그래서 PRIM 페이지 내용은 검색 엔진 요약과 다른 공식 출처(doc.navitia.io, transport.data.gouv.fr)로 확인했다. 브라우저 식별값을 바꿔 차단을 우회하는 방법은 쓰지 않았다.

## 0. 현재 차단 상태 (2026-11-26)
- **PRIM API 키 발급 보류.** 사용자 확인 결과, PRIM 사이트가 계속 새로고침되어 사용할 수 없다.
  - Chrome, Safari, 시크릿 모드, 쿠키 삭제를 모두 시도했지만 해결되지 않았다.
  - 기술 지원 문의와 키 발급은 나중에 진행한다. 지금은 PRIM 사이트에 대한 추가 조사, 문의, 인증 시도를 하지 않는다.
- 그동안 **Mock 데이터로 개발한다** (ARCHITECTURE.md "데이터 공급자 분리" 참고). Mock 데이터는 화면에 항상 DEMO로 표시한다.
- 실제 API 연결은 **미완료**다. 키 없이 연동 완료로 기록하지 않는다.
- GitHub Issue: #21 (키 발급), #22 (실제 연결), #23 (출처 표기 문구). 모두 `status: blocked`.

## 1. API 키 발급
- 🔎 PRIM 포털에서 계정을 만들고 로그인한 뒤, "Mes jetons d'authentification"(내 인증 토큰) 메뉴의 API 탭에서 키를 생성한다.
- ✅ transport.data.gouv.fr: API를 쓰려면 "PRIM 포털 계정이 있어야 하고 로그인되어 있어야 한다"고 안내한다.
- 🔎 키는 HTTP 헤더 `apikey`로 보낸다 (PRIM 기능 문서 PDF 2021–2023의 검색 요약).
- 🔎 Navitia 주소 형식: `https://prim.iledefrance-mobilites.fr/marketplace/v2/navitia/...`. PRIM 공지에 따르면 coverage 경로가 바뀐 적이 있다. ❓ 정확한 현재 경로는 첫 실제 요청으로 확인한다.

## 2. 무료 범위와 호출 제한
- 🔎 무료 서비스이고, 쿼터 증가 요청도 무료다 ("Ma consommation API" 페이지에서 요청).
- 출처마다 쿼터가 다르다 (**충돌**):

| API | PRIM 페이지 (🔎 검색 요약) | transport.data.gouv.fr (✅) |
|---|---|---|
| Navitia 일반 접근 v2 | 2024-03-13 이후 신규 계정은 1,000건/일 (이전 계정 20,000건/일) | 20,000건/일 |
| Prochains Passages 단건 요청 | 기본 1,000건/일, 증가 시 최대 1,000,000건/일 | 1,000,000건/일 |
| Prochains Passages 전체 요청 | 1,000건/일 (증가 시 1,500) | 1,000건/일 |

- → **신규 계정은 Navitia 1,000건/일이라고 가정하고 설계한다.** 실제 값은 계정의 "Ma consommation API"에서 확인한다.
- 🔎 오류 코드: 429 쿼터 초과, 401 접근 거부, 404 잘못된 요청, 500 API 사용 불가 (PRIM 기능 문서).
- ✅ Navitia 자체 오류: 429는 초당 요청이 너무 많을 때 돌려준다.
- 설계 결론: 캐시, 갱신 간격 제한, 요청 횟수 계산이 꼭 필요하다. 5개 앱이 키 하나를 같이 쓰면 쿼터를 금방 다 쓸 수 있다.

## 3. 주소 및 주변 역 검색 (✅ doc.navitia.io)
- `/coverage/{region}/places?q=...` (자동완성)
  - `type[]`: address, stop_area, poi, administrative_region
  - `from=lon;lat`를 주면 그 근처 결과를 먼저 보여준다
  - 페이지 나누기는 없다
- `/coverage/{region}/coords/{lon;lat}/places_nearby?type[]=stop_area`
  - 기본 반경 500m, 기본 10개, 가까운 순으로 정렬
- 개인정보: 집 주소 검색어와 좌표는 외부 API로 전송된다. 로그와 Git에는 남기지 않는다.

## 4. 실시간 교통편
- ✅ Navitia `/departures`, `/stop_schedules`
  - 기본값이 `data_freshness=realtime`이다
  - `date_time`(지연이 반영된 실제 시각)과 `base_date_time`(원래 시간표 시각)을 함께 준다
- ✅ transport.data.gouv.fr에 SIRI Lite 실시간 API 3종이 PRIM 링크로 등록되어 있다
  - Prochains passages 단건 요청, Prochains passages 전체 요청, 화면 안내 메시지
- ❓ Prochains Passages의 요청 파라미터 형식(MonitoringRef 등)과 Navitia 정류장 ID와의 대응 관계는 미확인. 첫 실제 요청으로 확인한다.

## 5. 귀가 경로 검색 (✅ doc.navitia.io `/journeys`)
- 주요 파라미터:
  - `from`, `to` (좌표 `lon;lat` 또는 ID)
  - `datetime`: `YYYYMMDDThhmmss`, coverage 현지 시각 기준. `+01:00` 같은 오프셋이나 `Z`도 받는다
  - `datetime_represents=departure|arrival`
  - `max_nb_transfers`: 기본 10
  - `max_duration_to_pt`: 도보로 대중교통까지 가는 최대 시간, 기본 1800초
  - `walking_speed`: 기본 1.12 m/s
  - `timeframe_duration`: 최대 86400초
  - `count`, `min_nb_journeys`, `data_freshness`
- 응답 구간(`sections`)의 `type`:
  - `street_network`(도보), `public_transport`(탑승), `transfer`(환승), `waiting`(대기) 등
  - 각 구간에 `departure_date_time`과 `arrival_date_time`이 있다
  - 탑승 구간에는 `display_informations`(노선, 방향, 색상)가 있다
- 기본 동작: "기본적으로 Navitia는 운행 중단을 반영하지 않고 경로를 계산한다." `data_freshness=realtime`을 지정해야 운행 중단을 피한 경로를 준다.
  - → 막차 계산에는 `realtime`을 쓰고, 응답의 `base_*` 시각과 비교해 "예정 / 실시간"을 표시한다.

## 6. 마지막 귀가 가능 경로 (환승 포함)
- ✅ 공식 문서 문구: "가장 늦은 출발을 찾으려면 `datetime_represents`를 사용해 운행 종료 전에 도착하는 경로를 검색한다."
- ✅ 응답의 `last` 링크는 "마지막 경로 도착일 + 232359 시각, `datetime_represents=arrival`" 형식이다.
- ❓ "막차" 전용 엔드포인트는 문서에 없다. 운행 종료 시각도 나오지 않는다.
- 계획 (가설, 실제 요청으로 검증할 것):
  1. `datetime_represents=arrival`과 늦은 도착 시각(예: 다음날 새벽)으로 `/journeys`를 요청한다.
  2. 받은 경로 중 가장 늦게 출발하는 것을 고른다.
  3. `next` / `prev` 링크로 그 이후 출발 경로가 더 없는지 확인한다.
  4. 모든 구간(도보, 환승)이 응답 안에서 이어져 있는지 확인한다.
  5. 확정할 수 없으면 UI에 "추정 / 미확인"으로 표시한다 (ARCHITECTURE 규칙).
- 권장 출발 시각 = 경로 출발 시각 − 안전 여유 5분. Navitia 경로 출발 시각에는 첫 도보 구간이 이미 포함되어 있으므로 도보 시간을 또 빼지 않는다.

## 7. 자정 이후 처리
- ✅ 모든 시각은 coverage 현지 시각이다. 응답 `context.timezone`에 `"Europe/Paris"`가 들어 있다.
- ❓ 자정을 넘는 운행(서비스 날짜), Noctilien 같은 심야 버스 포함 여부, DST 처리는 **문서에 언급이 없다**. 실제 요청으로 확인한다.
- 앱 쪽 규칙: 응답 시각을 Europe/Paris 기준으로 해석해 날짜를 포함한 절대 시각으로 바꾼다. "남은 시간"은 절대 시각끼리의 차이로 계산한다. DST 경계 fixture로 테스트한다.

## 8. 이용 약관과 출처 표기
- ✅ transport.data.gouv.fr: IDFM 네트워크 데이터의 라이선스는 "Licence mobilités"이고, 제공자는 Île-de-France Mobilités이다.
- 🔎 PRIM 라이선스 페이지 요약: Licence Mobilités는 **저작자 표시가 의무**이다. ODbL / OGL / CC-BY 2.0과 호환된다. 2022-12-01부터 적용됐다.
- 🔎 일부 PRIM API 페이지에는 ODbL이라고 적혀 있어 페이지끼리 내용이 다르다. 2022년 7월판 플랫폼 이용 약관(CGU)이 적용된다.
- ❓ 정확한 출처 표기 문구와 표시 위치, 키 공유 금지 여부, 캐시 허용 범위는 원문을 직접 읽지 못했다.
- 잠정 표기: 앱 화면과 README에 `Données : Île-de-France Mobilités (PRIM)` / `Data: Île-de-France Mobilités (PRIM)`, 그리고 데이터 갱신 시각을 넣는다. 약관 원문을 확인한 뒤 확정한다.

## 9. 키 보안 (설계 결정)
- 키는 `.env`(Git 제외)와 CI secrets에만 둔다.
- 배포된 앱 안에 들어간 키는 비밀로 볼 수 없다 (ARCHITECTURE). 과제 시연용으로는 사용자 로컬 설정에 키를 넣는 방식으로 하고, 공개 배포용 프록시는 후속 과제로 둔다.

## 10. 사용자 작업 (API 키 발급)
1. 브라우저에서 https://prim.iledefrance-mobilites.fr/ 에 접속해 계정을 만든다 (이메일 인증).
2. 로그인한 뒤 내 계정 → "Mes jetons d'authentification"에서 API 키를 생성한다.
3. 사용할 API 페이지(Navitia 일반 접근 v2, Prochains Passages 단건 요청)에서 구독이나 접근 신청이 필요한지 확인한다.
4. 키는 채팅에 붙여넣지 않는다. Claude가 만들어 둔 `.env` 파일의 `PRIM_API_KEY=` 뒤에 사용자가 직접 넣는다.
5. 가능하면 "Ma consommation API" 화면의 쿼터 숫자를 알려준다. 키 값은 알려주지 않는다.

## 출처
- Navitia 공식 문서: https://doc.navitia.io/ (✅ 직접 읽음)
- transport.data.gouv.fr IDFM 데이터셋: https://transport.data.gouv.fr/datasets/reseau-urbain-et-interurbain-dile-de-france-mobilites (✅)
- PRIM Navitia v2: https://prim.iledefrance-mobilites.fr/en/apis/idfm-navitia-general-v2 (🔎)
- PRIM Prochains Passages: https://prim.iledefrance-mobilites.fr/en/apis/idfm-ivtr-requete_unitaire (🔎)
- PRIM 서비스 안내: https://prim.iledefrance-mobilites.fr/en/notre-offre (🔎)
- PRIM 이용 약관: https://prim.iledefrance-mobilites.fr/en/conditions-utilisation (🔎)
- PRIM 라이선스: https://prim.iledefrance-mobilites.fr/en/licences (🔎)
- PRIM 플레이그라운드 사용법: https://prim.iledefrance-mobilites.fr/en/aide-et-contact/documentation/prise-en-main-des-api/prise-en-main-des-api-calculateur-ile-de-france-mobilites/utilisation-du-playground (🔎)
- PRIM 기능 문서 PDF: https://prim.iledefrance-mobilites.fr/content/files/2022/10/Documentation-fonctionnelle--Octobre-2022.pdf (🔎)
