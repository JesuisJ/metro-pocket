# Android 개발 환경 (TASK 008-B, 2026-12-05 검증)

Android Studio 없이 **명령줄 도구만으로** 만든 환경입니다. 관리자 권한, `.zshrc` 같은 전역 설정 변경은 쓰지 않았습니다.
SDK, 에뮬레이터 이미지, 캐시, 빌드 결과물은 모두 iCloud 동기화 밖에 있고 Git에 올리지 않습니다.

## 1. 설치된 도구와 버전 (이 Mac에서 실제 실행으로 확인)

| 도구 | 버전 | 경로 | 확인 방법 |
|---|---|---|---|
| JDK | Eclipse Temurin 17.0.21.1+2 | `~/Library/Java/JavaVirtualMachines/temurin-17.jdk` | `java -version` |
| SDK Command-line Tools | 24.0 (`sdkmanager` = Android CLI 1.1.17123800 래퍼) | `~/Library/Android/sdk/cmdline-tools/latest` | `android --no-metrics --version` |
| Platform Tools (adb) | 37.0.3 | `~/Library/Android/sdk/platform-tools` | `adb version` |
| Build Tools | 36.0.0 | `~/Library/Android/sdk/build-tools/36.0.0` | `source.properties` |
| Platform | android-37.0 (rev 2), **android-37.1 (rev 1)** | `~/Library/Android/sdk/platforms` | `source.properties` |
| Emulator | 37.3.10 (build 16970787) | `~/Library/Android/sdk/emulator` | `emulator -version` |
| System image | `system-images;android-36;default;x86_64` rev 2 | `~/Library/Android/sdk/system-images` | `source.properties` |
| AVD | `metro_pocket_api36` (pixel_7 프로필, RAM 2 GB, GPU 사용) | `~/.android/avd` | `avdmanager list avd` |
| Gradle (Wrapper) | 9.6.1, SHA-256 고정 | `~/.gradle/wrapper/dists` | `gradlew --version` |
| AGP / Kotlin / Compose | 9.3.1 / 2.4.21 / BOM 2026.11.01 (ui 1.13.0) | `~/.gradle/caches` | 빌드 성공, 앱 화면에 Kotlin 2.4.21 표시 |

- `platforms;android-37.1`은 처음 계획(37.0)에 없던 패키지입니다. Compose 1.13.0의 AAR 메타데이터가 **compileSdk 37.1 이상**을 요구해서 빌드가 실패했고, 그래서 추가했습니다(64 MB). 라이선스는 같은 `android-sdk-license`입니다.
- `gradlew --version`의 "Kotlin 2.3.21"은 Gradle 빌드 스크립트용 내장 Kotlin입니다. 앱 코드는 KGP 2.4.21로 컴파일됩니다.
- 버전 선택 근거(공식 호환표): [TASK008_ANDROID_PLAN.md §13.4](TASK008_ANDROID_PLAN.md)

## 2. 재현 방법

모든 명령은 저장소 루트에서 실행합니다. 환경 변수는 명령마다 `scripts/android-env.sh`로 불러옵니다.

```sh
. scripts/android-env.sh                     # JAVA_HOME, ANDROID_HOME, PATH (현재 셸에만 적용)
sh scripts/android-sdk-install.sh            # 사용자가 직접 실행: 라이선스 전문 표시 → "yes" 입력 시 SDK 패키지 설치
android --no-metrics sdk install "platforms;android-37.1"   # Compose 1.13에 필요
avdmanager create avd -n metro_pocket_api36 -k "system-images;android-36;default;x86_64" -d pixel_7
#   이후 ~/.android/avd/metro_pocket_api36.avd/config.ini에서 hw.gpu.enabled=yes, hw.keyboard=yes
emulator -avd metro_pocket_api36 -no-boot-anim -no-snapshot-save -no-metrics &
adb wait-for-device; adb shell getprop sys.boot_completed   # 1이 나오면 부팅 완료
sh scripts/android-smoke.sh build            # 검증용 앱 APK 빌드
sh scripts/android-smoke.sh run              # 에뮬레이터에 설치 후 실행
```

JDK, cmdline-tools, Gradle은 공식 체크섬을 확인한 뒤 수동으로 풀어 설치했습니다(§4).

## 3. 사용 기록(Analytics) 수집

- `sdkmanager`는 이제 새 Android CLI를 대신 실행하는 래퍼이고, Android CLI는 기본적으로 사용 기록(명령 이름, 옵션 이름)을 Google에 보냅니다.
- **끄는 방법은 명령마다 `--no-metrics`를 붙이는 것뿐**입니다(공식 문서 기준, 영구 설정은 문서에 없음). 이 저장소의 스크립트는 모두 `android --no-metrics ...`를 씁니다. 에뮬레이터도 `-no-metrics`로 실행합니다.
- `sdkmanager ...`(래퍼)는 `--no-metrics`를 전달하지 않으므로 **쓰지 않습니다**. 버전 확인도 `android --no-metrics --version`을 씁니다.
- 검증: `--no-metrics`를 붙인 명령을 여러 번 실행한 뒤에도 기록 대기열(`~/.android/cli/analytics/metrics/spool`)의 파일 수가 늘지 않았습니다(4건 그대로). 이 4건은 옵션을 알기 전 첫 실행에서 생긴 것입니다.
- ⚠️ 검증 뒤 버전 정리 중에 실수로 래퍼 `sdkmanager --version`을 한 번 실행해 기록이 1건 늘었습니다(5건, 18:35). 래퍼는 `--no-metrics`를 전달하지 않으므로 앞으로도 쓰지 않습니다. 대기열 파일 삭제는 PO 승인 후에만 합니다.
- `~/.android/analytics.settings`의 `hasOptedIn`은 `false`입니다(Android Studio 계열 도구의 수집 동의 안 함).

## 4. 다운로드량과 디스크 사용량 (휴대폰 핫스팟)

| 항목 | 다운로드 | 측정 방법 |
|---|---|---|
| JDK 17 | 181 MB | 파일 크기, SHA-256 일치 |
| cmdline-tools 24.0 | 149 MB | 파일 크기, SHA-1 일치 |
| Android CLI 첫 실행 시 자동 다운로드 | 약 200 MB | 추정(압축 해제 282 MB) |
| SDK 패키지 5종 (사용자 실행) | 약 1.49 GB (공식 목록 합계). 실제 en0 수신 1.66 GB (다른 트래픽 포함) | 공식 목록, `netstat -ib` |
| Gradle 9.6.1 | 141 MB | 파일 크기, SHA-256 일치 |
| Maven 의존성 (AGP, Kotlin, Compose 등) | 약 0.26 GB | `netstat -ib` 차이 |
| platform android-37.1 | 64 MB (en0 71 MB) | 진행 표시, `netstat -ib` |
| **합계** | **약 2.6–2.7 GB** | 예상 2.3–2.6 GB, 실제로는 CLI 자동 다운로드와 37.1이 더해짐 |

| 위치 | 디스크 |
|---|---|
| JDK | 287 MB |
| Android SDK (`~/Library/Android/sdk`) | 4.0 GB (system-images 1.9, emulator 1.4, platforms 0.3, build-tools 0.19, cmdline-tools 0.17) |
| AVD | 715 MB (데이터 파티션은 실제 사용분만 차지) |
| Android CLI 번들 (`~/.android/cli`, `~/.android/bin`) | 282 MB |
| Gradle (`~/.gradle`) | 1.0 GB |
| 빌드 결과물 (`~/Library/Caches/metro-pocket/android`) | 39 MB |
| 받은 설치 파일 보관 (`~/Library/Caches/metro-pocket/downloads`) | 465 MB |
| **합계** | **약 7.0 GB** (예상 6.5–9.5 GB) |

## 5. 검증용 최소 앱 (`tools/android-smoke`)

- Métro Pocket MVP가 **아닙니다**. Kotlin + Jetpack Compose 빌드, APK 설치, 실행, 화면 표시만 확인합니다.
- 인터넷 권한이 없습니다. 실제 데이터, 주소, API 토큰을 쓰지 않습니다.
- 빌드 결과물, Gradle 프로젝트 캐시, Kotlin 캐시는 모두 `~/Library/Caches/metro-pocket/android/android-smoke/`에 생깁니다. 저장소 안에는 생기지 않습니다.
- 증거: [docs/evidence/android/smoke-app-emulator.png](evidence/android/smoke-app-emulator.png)

## 6. 알려진 사항

- Android Studio는 Intel Mac 지원을 줄여 가는 중이라 설치하지 않았습니다(TASK 008-A).
- 에뮬레이터 로그의 `ERROR | Setting read-only feature 'GLAsyncSwap'`는 GPU 기능 설정 메시지이며, 부팅과 화면 표시에는 영향이 없었습니다.
- 에뮬레이터 gRPC는 기본값(토큰 필요)을 유지했습니다. 외부에 포트를 열지 않습니다.
- (TASK 008-C) AVD는 하드웨어 키보드가 켜져 있어(`hw.keyboard=yes`) 화면 키보드가 기본으로 나오지 않습니다. `scripts/test-android.sh`는 키보드 검증 동안만 `show_ime_with_hard_keyboard`를 1로 바꾸고 끝나면 원래 값(0)으로 되돌린 뒤 확인합니다. 글자 크기(`font_scale`)도 같은 방식입니다.
- (TASK 008-C) Métro Pocket 앱: `sh scripts/android-app.sh build|emulator|run`, 전체 검증 `sh scripts/test-android.sh`. 빌드 결과물은 `~/Library/Caches/metro-pocket/android/metro-pocket/`에 생깁니다.

## 7. 키보드 설정 (TASK 008-E, 2026-12-09)

사용자가 에뮬레이터에서 키보드로 입력할 수 없다고 보고. 조사 결과와 바꾼 설정:

| 설정 (에뮬레이터 안 Android 설정) | 변경 전 | 변경 후 | 이유 |
|---|---|---|---|
| `secure show_ime_with_hard_keyboard` | 0 | **1** | AVD에 하드웨어 키보드(`hw.keyboard=yes`)가 있어 Android가 화면 키보드를 숨겼음. 화면 키보드를 마우스로 눌러 입력할 수 있게 함 |
| `secure enabled_input_methods` | `com.android.inputmethod.latin/.LatinIME` (영어만) | `…LatinIME;-921088104;843948332` (영어 + 프랑스어) | 영어 화면 키보드는 e를 길게 눌러도 "3"만 나와 é를 입력할 수 없었음. 프랑스어(AZERTY)는 é è ê ë 제공 |
| `secure selected_input_method_subtype` | -921088104 (en_US) | 843948332 (fr) | 앱 기본 언어가 프랑스어. 🌐 키로 영어 전환 가능 |

- 값은 LatinIME APK의 `res/xml/method.xml`에 적힌 subtypeId(en_US `0xc9194f98`, fr `0x324da12c`)입니다.
- AVD 설정 파일(`config.ini`)은 바꾸지 않았습니다. `hw.keyboard=yes`(Mac 키보드 전달)는 그대로 둡니다.
- `sh scripts/android-app.sh run`이 매번 이 세 값을 확인하고 다르면 다시 맞춥니다.
- 확인된 사실: 앱은 하드웨어 키보드 입력을 받습니다(에뮬레이터 가상 키보드 장치로 보낸 글자가 입력칸에 들어감).
- **확인하지 못한 것:** Mac의 물리 키 입력이 에뮬레이터 창까지 전달되는지는 자동으로 재현할 수 없었습니다(macOS 키 입력을 보내는 데 필요한 권한·도구를 사용하지 않음). 조사 당시 macOS 입력 소스가 **한글 2벌식**이었고, 한글 입력 상태에서는 키가 에뮬레이터에 전달되지 않을 수 있습니다. Mac 키보드로 입력할 때는 입력 소스를 **ABC**로 바꿔 주세요.

