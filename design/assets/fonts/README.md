# 폰트 (로컬 번들)

| 파일 | 폰트 | 라이선스 | 출처 |
|---|---|---|---|
| `PixelifySans-wght.ttf` | Pixelify Sans (가변 굵기 400–700) | SIL Open Font License 1.1 (`OFL-PixelifySans.txt`) | github.com/google/fonts `ofl/pixelifysans` |
| `PressStart2P-Regular.ttf` | Press Start 2P | SIL Open Font License 1.1, 예약 폰트 이름 "Press Start 2P" (`OFL-PressStart2P.txt`) | github.com/google/fonts `ofl/pressstart2p` |

- 2026-11-26에 내려받았다. 파일은 수정하지 않았다. 예약 폰트 이름 조항은 수정본에만 적용된다.
- OFL은 라이선스 파일을 함께 넣으면 앱에 포함해 재배포할 수 있다. 폰트 단독 판매는 금지다. 네이티브 앱에서 오프라인으로 쓸 수 있다.
- 프랑스어 글자 확인 (cmap 검사):
  - 두 폰트 모두 é è ê ë à â ä î ï ô ö ù û ü ç œ æ, 대문자, ’ « » – — … € · × › 를 포함한다.
  - `→`, `⌂`는 Pixelify Sans에 없다. `⌂`는 Press Start 2P에도 없다. 픽셀 폰트 영역에서는 이 두 글자를 쓰지 않는다.
