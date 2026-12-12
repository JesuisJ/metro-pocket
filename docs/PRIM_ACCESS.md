# PRIM 접근 문제 조사 (TASK 012-A)

- **조사일:** 2026-12-12 (Europe/Paris)
- **실제 API 요청:** 하지 않았다. API 키도 없다.
- **하지 않은 일:** 계정 생성, 로그인, 약관 동의, 문의 발송은 하지 않았다.
- 이전 조사: [API_RESEARCH.md](API_RESEARCH.md) (2026-11-26)
- **신뢰도 표시:**
  - ✅ 공식 페이지를 직접 읽음
  - 🔎 검색 결과 요약만 봄(공식 페이지 원문 미열람)
  - ❓ 미확인

## 1. 조사 방법과 한계
- **내장 브라우저(로그인 없음):** PRIM 공식 페이지를 열었다.
  - 쿠키 배너는 "Je refuse"(거부)를 골랐다.
  - 새로고침이 반복되자 서버에 반복 요청이 가지 않도록 조사를 멈췄다. 이후 사이트 접근 승인이 끊겨 더 열지 않았다.
- **명령줄 자동 요청(`curl`):** PRIM이 HTTP 403을 돌려준다(2026-11-26과 같음). 브라우저로 위장하는 우회는 하지 않았다.
- **다른 출처:**
  - transport.data.gouv.fr IDFM 데이터셋 페이지는 직접 읽었다(✅).
  - IDFM 오픈데이터 포털 라이선스 페이지는 TLS 오류로 읽지 못했다(❓).
  - PRIM 라이선스 페이지는 403이었다(❓).

## 2. 서비스 운영 상태와 무한 새로고침
**사이트는 운영 중이다(✅, 2026-12-12).**
- 홈 페이지에 2026-09-22자 공지가 있다.
- 지난 30일 요청 수가 표시된다: Prochains Passages 단건 약 3억 6,675만 건, Navitia 일반 접근 약 2,922만 건.

**새로고침 반복을 재현했다(✅, 로그인하지 않은 상태).**
- API 상세 페이지(`/en/apis/idfm-navitia-general-v2`)와 도움말 페이지가 몇 초마다 스스로 다시 불러와졌다.
  - 브라우저 기록상 탐색 유형은 `reload`였다.
  - 다시 불러올 때마다 쿠키 배너가 다시 나타나 선택이 저장되지 않았다.
- 매 로드마다 브라우저 콘솔에 오류 3종이 찍혔다.
  - React 오류 #418: 서버가 만든 HTML과 브라우저 화면이 서로 다르다는 오류
  - 한 리소스의 HTTP 405(Method Not Allowed)
  - 잘못된 내부 링크(`//`) 경고
- `/fr` 주소로 들어가도 `/en`으로 바뀌었다. 언어 판별과 다시 불러오기가 엮여 있을 가능성이 있다(❓ 추정).
- 홈 페이지는 처음에는 안정적이었지만, 몇 번 이동한 뒤에는 홈 페이지도 반복했다.

**결론:**
- 사용자 브라우저나 쿠키만의 문제가 아니라 **사이트 쪽 오류일 가능성이 높다.**
  - 2026-11-26에 사용자가 Chrome, Safari, 시크릿 모드, 쿠키 삭제를 모두 시도했지만 실패했다.
  - 이번에 Claude의 별도 브라우저에서도 로그인 없이 같은 현상이 났다.
- 사용자가 고칠 수 있는 방법은 확인되지 않았다.
- 시도해 볼 우회책(효과 미확인 ❓):
  1. 영어 주소(`/en/...`)로 바로 접속
  2. 다른 기기(휴대폰)로 로그인
  3. 페이지가 잠깐 멈춘 사이에 로그인 링크를 누르기. 로그인 링크는 `connect.iledefrance-mobilites.fr`로 가며, 이 도메인은 별개의 인증 서버다(✅).
- 해결되지 않으면 공식 지원에 문의한다(5절).

## 3. API 키(토큰) 발급 절차 (✅ 공식 문서 "Générer un jeton pour accéder aux API", 2024-11-28 갱신)
1. PRIM 계정으로 로그인한다. 로그인은 `connect.iledefrance-mobilites.fr`(IDFM 인증 서버)에서 한다.
2. 개인 메뉴에서 **"Mes jetons d'authentification"** 페이지를 연다.
3. **"API"** 탭에서 **"Générer mon jeton"** 을 누른다.
4. 토큰 전체는 **한 번만** 보인다. 그 뒤에는 앞 4자와 뒤 4자만 보인다.
   - 다시 발급하면 이전 토큰은 무효가 된다.
5. 요청할 때 HTTP 헤더 `apikey`에 토큰을 넣는다. 공식 예시는 Postman의 "API Key" 필드다.

**API 구독:**
- 🔎 비공식 자료(커뮤니티 프로젝트)에 따르면 토큰은 구독한 API에만 쓸 수 있고, 구독하지 않으면 401이 난다.
- ❓ 공식 문서로는 아직 확인하지 못했다. 로그인 후 각 API 페이지에 구독 버튼이 있는지 확인한다.

## 4. 무료 조건과 요청량 제한
- ✅/🔎 PRIM API 사용 요금은 없다. 쿼터 증가 신청도 무료다. 신청은 로그인 후 "Ma consommation API" 페이지에서 한다.
- **2024-03-13부터 신규 사용자의 기본 쿼터가 낮아졌다**(🔎 PRIM "Notre offre"와 Navitia API 페이지 요약).

| API | 신규 토큰 기본값 | 증가 시 | 출처 |
|---|---|---|---|
| Navitia 일반 접근 v2 (경로·장소·출발) | 1,000건/일, 5건/초 (2024-03~09 발급 토큰 기준) | 신청 가능, 상한 ❓ | 🔎 PRIM API 페이지 |
| Prochains Passages 단건 요청 (실시간) | 1,000건/일 | 최대 1,000,000건/일 | 🔎 PRIM "Notre offre" |
| Prochains Passages 전체 요청 | 1,000건/일 | 1,500건/일 | 🔎 PRIM "Notre offre" |
| Messages Info Trafic (Navitia) | ❓ | ❓ | transport.data.gouv.fr: 20,000건/일 ✅ |

- transport.data.gouv.fr에는 Navitia 20,000건/일, Prochains Passages 단건 1,000,000건/일이 적혀 있다(✅). 이전 계정이나 증가된 값으로 보인다. **설계는 신규 토큰 기본값인 1,000건/일을 기준으로 한다.**
- **2024-09 이후 발급 토큰의 정확한 값은 확인하지 못했다(❓).** 키를 받으면 "Ma consommation API"에서 확인한다.
- 🔎 Prochains Passages 데이터는 1분에 한 번 갱신되므로 그보다 자주 요청하지 말라고 안내한다.

## 5. 공식 기술 지원
**연락 경로(✅ "Aide et contact" 페이지, 2026-12-12):**
- 이메일: `contact-prim@iledefrance-mobilites.fr`
- 페이지 안 문의 양식: 이메일과 메시지(최대 1,000자)
- PRIM 커뮤니티 Slack
- FAQ

**문의 초안(발송하지 않음):** 사용자가 직접 보낼지 결정한다. 이메일로 보내거나 양식에 붙여 넣는다. 아래 프랑스어 초안은 양식의 1,000자 제한 안에 든다.

> **Objet : Impossible d'accéder à mon compte PRIM – la page se recharge en boucle**
>
> Bonjour,
>
> Je souhaite générer un jeton API (page « Mes jetons d'authentification ») pour utiliser le Calculateur Île-de-France Mobilités et les Prochains Passages.
>
> Depuis le 26 novembre 2026, les pages de PRIM se rechargent en boucle toutes les quelques secondes, ce qui m'empêche de me connecter et d'accéder à mon espace. J'ai essayé Chrome et Safari (macOS), la navigation privée et la suppression des cookies, sans succès. Le 12 décembre 2026, le problème se produisait encore, même sans être connecté (par ex. /en/apis/idfm-navitia-general-v2). La console affiche à chaque chargement une erreur React #418 et une réponse HTTP 405.
>
> Pourriez-vous m'indiquer une solution ou un autre moyen d'obtenir mon jeton ?
>
> Merci d'avance,
> [Prénom Nom]

**한국어 번역:**

> **제목: PRIM 계정에 접근할 수 없음 – 페이지가 계속 새로고침됨**
>
> 안녕하세요.
>
> Calculateur Île-de-France Mobilités와 Prochains Passages API를 쓰기 위해 API 토큰을 발급받고 싶습니다(“Mes jetons d'authentification” 페이지).
>
> 2026년 11월 26일부터 PRIM 페이지가 몇 초마다 계속 다시 불러와져서, 로그인하거나 제 공간에 들어갈 수 없습니다. macOS의 Chrome과 Safari, 시크릿 모드, 쿠키 삭제를 모두 시도했지만 해결되지 않았습니다. 2026년 12월 12일에도 로그인하지 않은 상태에서 같은 문제가 있었습니다(예: /en/apis/idfm-navitia-general-v2). 브라우저 콘솔에는 로드할 때마다 React 오류 #418과 HTTP 405 응답이 나타납니다.
>
> 해결 방법이나 토큰을 받을 다른 방법을 알려 주실 수 있을까요?
>
> 미리 감사드립니다.
> [이름]

- 문의에 계정 비밀번호, 집 주소, 토큰을 넣지 않는다.
- 2026-12-12 관찰 내용은 Claude의 내장 브라우저에서 확인한 것이다. 사용자가 보내기 전에 자신의 브라우저에서도 같은지 확인하면 더 정확하다.

## 6. 사용자가 직접 할 일 (최소 단계)
1. **(선택) 우회 시도:** 다른 기기(휴대폰)나 영어 주소로 https://prim.iledefrance-mobilites.fr/en 에 들어가 "Login"을 누른다.
2. **안 되면 문의:** 5절 초안을 `contact-prim@iledefrance-mobilites.fr`로 보낸다. 사용자 본인 이메일 계정에서 보낸다.
3. **로그인되면 토큰 발급:**
   - 약관(CGU)을 직접 읽고 동의한다.
   - "Mes jetons d'authentification" → "API" 탭 → "Générer mon jeton"을 누른다.
   - Navitia 일반 접근 v2와 Prochains Passages 단건 요청 페이지에 구독 버튼이 있는지 확인한다.
4. **토큰 보관:** 채팅, GitHub, 스크린샷에 넣지 않는다. 프로젝트 루트의 `.env` 파일(Git 제외)에 `PRIM_API_KEY=` 뒤에 직접 붙여 넣는다.
5. **Claude에게 알려 줄 것:** "Ma consommation API"의 쿼터 숫자만 알려 준다. 토큰 값은 알려 주지 않는다.

Issue #21은 실제 토큰 발급과 첫 접근 확인 전까지 닫지 않는다.

## 7. 출처 (확인일 2026-12-12)
- ✅ PRIM 홈: https://prim.iledefrance-mobilites.fr/en
- ✅ 토큰 발급 안내: https://prim.iledefrance-mobilites.fr/fr/aide-et-contact/documentation/donnees-disponibles/api/generer-un-jeton-pour-acceder-aux-api
- ✅ 도움말·문의: https://prim.iledefrance-mobilites.fr/en/aide-et-contact
- ✅ transport.data.gouv.fr IDFM 데이터셋(API 목록과 쿼터): https://transport.data.gouv.fr/datasets/reseau-urbain-et-interurbain-dile-de-france-mobilites
- 🔎 PRIM "Notre offre"(쿼터 정책): https://prim.iledefrance-mobilites.fr/en/notre-offre
- 🔎 Navitia 일반 접근 v2: https://prim.iledefrance-mobilites.fr/en/apis/idfm-navitia-general-v2
- 🔎 PRIM 라이선스: https://prim.iledefrance-mobilites.fr/en/licences (자동 요청 403)
- ❓ IDFM 오픈데이터 라이선스: https://data.iledefrance-mobilites.fr/pages/licences/ (TLS 오류로 못 읽음)
- 🔎 인증 시스템 기능 문서(PDF, 2024-01): https://prim.iledefrance-mobilites.fr/content/files/2024/01/-FR--Documentation-fonctionnelle-PRIM---Syst-me-d-authentification-.pdf
