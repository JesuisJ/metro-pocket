# TASK 010-E — Windows AI 기반 최종 검증 (2026-12-12, Issue #18)

## 기준과 한계
- **사용자 결정(2026-12-12):** 실제 Windows PC가 없다. 그래서 AI 기반 자동 검증을 프로젝트 진행 승인 기준으로 쓴다. VM, Boot Camp, 유료 클라우드 PC는 쓰지 않는다.
- **이 문서의 "자동 검증 완료"는 실제 Windows PC 검수 완료가 아니다.** 실제 PC 검수와 사용자 시각 검수는 하지 않았고, 후속 항목으로 남는다.
- **증거:**
  - 주 증거: main run [48691726706](https://github.com/JesuisJ/metro-pocket/actions/runs/48691726706)(commit 47eae14). GUI 200/200 × 3회 연속, 공통 로직 77/77 × 4개 환경.
  - 보강 run: [48923870587](https://github.com/JesuisJ/metro-pocket/actions/runs/48923870587)(브랜치 `task-010e-windows-verify`). 기존 증거에 없던 복사·붙여넣기 검사 4개를 추가했다. **결과: 성공, GUI 204/204 × 3회 연속, 공통 로직 77/77 × 4개 환경**(commit 95ee5b7). 새 ZIP의 SHA-256은 빌드마다 달라지고, Artifact는 2026-12-26 03:25 UTC에 만료된다.
  - 실행 환경: GitHub windows-2025 runner(Windows Server 2025, 1024×768, 배율 100%). 앱은 CI가 만든 ZIP을 새 폴더에 풀어 실행한다.
  - 입력: 실제 마우스·휠·키 입력 이벤트(SendInput)와 UI Automation으로 확인했다.

## 항목별 상태

상태: **자동 검증 완료** / **추가 자동 검증 필요** / **시각적 검수 대기** / **실제 기기에서만 검증 가능**

| 항목 | 상태 | 근거(검사 이름 · run) | 남은 것 |
|---|---|---|---|
| 앱 실행 및 종료 | 자동 검증 완료 | 실행 5번(동작 줄이기, FR, 재실행, 좁은 창, 넓은 창) + 반복 실행 3번이 모두 정상 종료(exit 0, `reduced_exit0`, `run1_exit0`…`repeat3_exit0`). 잘못된 옵션 5종은 오류 코드로 종료 | SmartScreen 경고와 실제 PC 첫 실행은 실제 기기에서만 |
| Home / Route / Settings 화면 | 자동 검증 완료 · 시각적 검수 대기 | 화면 요소 존재 검사(`home_has_*` 13, `route_has_*` 6, `settings_has_*` 10), 화면 안에 들어가는지(`fits_*`), 스크린샷 44장 × 3 | 사용자 시각 검수 |
| Mochi 6상태 및 애니메이션 | 자동 검증 완료 · 시각적 검수 대기 | 시나리오별 상태(`scenario_*` 14), 프레임 변화(`mochi_frames_state`, `mochi_pixels_animate`, `train_pixels_animate`), 동작 줄이기 설정 존중(`reduced_motion_static`) | 실제 화면에서 보이는 속도·부드러움 |
| 카운트다운 계산 | 자동 검증 완료 | 공통 로직 77개(fixture checkpoint 포함), sweep 1,359줄이 4개 OS 시간대에서 해시 일치, 실행 중 감소(`countdown_decreases`) | — |
| 막차 및 다음 교통편 표시 | 자동 검증 완료 | 마지막 탑승·도착·+1(`home_has_last-boarding`, `home_has_arrival`, `leave_by_plus_one`), 다음 열차 문구(`next_departure_text`), 탑승 가능 배지(`home_has_catch-badge`), 경로 시각(`route_*`) | — |
| FR / EN 언어 전환 | 자동 검증 완료 | `lang_en_click`, `english_tabs`, `english_home`, 재실행 후 유지(`relaunch_language_en`), Ctrl+L(`shortcut_ctrl_l_language`) | 번역 문구 품질은 시각적 검수 대기 |
| 주소 저장 및 재실행 후 유지 | 자동 검증 완료 | 입력·저장·파일 기록(`address_typed`, `save_click`, `settings_file`), 재실행 복원(`relaunch_address`, `relaunch_station`, `relaunch_location_off`) | — |
| 악센트 문자 입력 | 자동 검증 완료(유니코드 키 이벤트) | ô가 들어간 가상 주소를 키 이벤트로 입력(`address_typed`), â가 들어간 값을 붙여넣기(010-E) | 실제 AZERTY 배열, dead key, IME 조합은 실제 기기에서만 |
| 복사 및 붙여넣기 | 자동 검증 완료(010-E 보강 run) | 주소 칸에 Ctrl+V(`paste_ctrl_v`), Ctrl+A·Ctrl+C로 클립보드에 복사(`copy_ctrl_c`), 이후 비우기(`clear_after_clipboard`) | 오른쪽 클릭 메뉴, 다른 앱과의 왕복은 실제 기기에서만 |
| 창 크기 변경 | 자동 검증 완료 | 마우스로 창 테두리 끌기(`resize_by_mouse_narrow`, `resize_by_mouse_regular`), 화면보다 큰 창 제한(`window_clamped_to_screen`) | 배율 125% 이상, 다중 모니터는 실제 기기에서만 |
| 좁은 화면 레이아웃 | 자동 검증 완료 · 시각적 검수 대기 | `layout_narrow`, `narrow_bottom_tabs`, `fits_*_narrow`, `timeline_*_narrow`, 넓은 화면(`layout_wide`, `wide_cards_side_by_side`) | 사용자 시각 검수 |
| DEMO 시나리오 변경 | 자동 검증 완료 | 14개 시나리오를 실제 클릭으로 바꾸고 공통 로직이 계산한 Mochi 상태와 비교 | — |
| 시계 일시정지 및 재개 | 자동 검증 완료 | `pause_click`, `clock_paused`(2초간 그대로, “II”), `clock_resumed`, `clock_restarted` | — |
| 자정 이후 날짜 처리 | 자동 검증 완료 | `scenario_after-midnight`, `leave_by_plus_one`, `route_arrival_plus_one`, DST 봄·가을 시나리오, 공통 로직 시간 테스트 | Windows에서 PC 시간대가 UTC가 아닌 경우는 실제 기기에서만(공통 로직은 Ubuntu 3개 시간대로 확인) |
| 오류 및 오래된 데이터 처리 | 자동 검증 완료 | `scenario_api-error`·`no-route`·`transfer-fail`·`permission-denied`(UNKNOWN, 시각 미표시), `scenario_stale-data`(안내 문구), `route_unknown`, 잘못된 옵션 5종 | — |
| 보안 및 개인정보 처리 | 자동 검증 완료(일부 추가 필요) | 로그에 장소 없음(`logs_have_no_places`), 테스트는 가상 주소만 사용, 비밀정보 검사 CLEAN, 네트워크 요청 코드 없음(PRIM stub) | 설정 파일 ACL 확인은 추가 자동 검증 필요(TASK011 Q-11) |
| Windows 실행 ZIP 무결성 | 자동 검증 완료 | main run ZIP의 SHA-256 `959F3039…0423BE5`를 Mac `shasum`으로 다시 계산해 Artifact의 `.sha256`과 일치 확인 | 코드 서명 없음(SmartScreen), 재현 가능 빌드 아님 |

## 결론
- 자동 검증할 수 있는 핵심 기능은 모두 증거가 있다.
- 치명적 오류와 핵심 기능 오류는 발견되지 않았다. 이번에 앱 코드는 바꾸지 않았다.
- **실제 Windows PC 검수: 미실행.**
- **사용자 시각 검수: 대기**(검수 자료 `docs/review/windows/index.html`).
- 실제 기기에서만 확인할 수 있는 항목: SmartScreen, HiDPI, 다중 모니터, 실제 키보드·IME, Narrator, 고대비, 터치, 장시간 실행, Windows 10·ARM64, UTC가 아닌 PC 시간대.
