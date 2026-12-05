# TASK 008-A — Android 개발 환경 조사 및 구현 계획

- 작성일: 2026-11-30
- 관련 Issue:
  - #15 Android 개발 환경 구축: 이번 조사 단계
  - #16 Android 네이티브 앱: 구현 단계, 아직 시작 전
- 상태: **조사와 계획만 했습니다.** 설치하거나 구현하거나 시스템을 바꾼 것은 없습니다.
- 표기 규칙: 이 문서의 정보는 세 가지로 나눠 표시합니다.

| 표기 | 뜻 |
|---|---|
| ✅ 확인 | 이 Mac에서 명령을 직접 실행해서 확인한 사실 |
| 📄 공식 | 공식 문서에서 확인한 사실 (2026-11-30에 읽음) |
| ⚠️ 추정 | 아직 검증하지 않은 예상. 설치 단계에서 확인해야 함 |

---

## 1. 현재 개발 환경 (✅ 확인)

| 항목 | 값 |
|---|---|
| 기기 | Intel MacBook Pro 2020 |
| CPU | Intel Core i5-1038NG7 (10세대 Ice Lake), 4코어 8스레드, `x86_64` |
| 가상화 | `kern.hv_support = 1` (Apple Hypervisor.framework 사용 가능), CPU 플래그에 `VMX` 있음 |
| RAM | 16 GB |
| 디스크 | 여유 공간 82 GiB (APFS 932 GiB 중 사용률 92%) |
| GPU | Intel Iris Plus Graphics (Metal 3) |
| macOS | 26.2 (빌드 25C56) |
| Homebrew | 7.0.16 (`/usr/local`) |
| Git / gh | 2.50.1 / 2.106.0 |
| Xcode | 26.2 (iOS 작업용, Android와 관계없음) |
| 저장소 위치 | `~/Desktop/projects/metro-pocket` (**iCloud 동기화 Desktop**: Desktop 폴더에 `com.apple.file-provider-domain-id` 속성이 있음) |

## 2. 설치된 도구와 부족한 도구 (✅ 확인)

| 도구 | 상태 | 비고 |
|---|---|---|
| JDK | ❌ 없음 | `/usr/bin/java`는 Apple이 둔 안내용 실행 파일이고, 실제 실행하면 "Unable to locate a Java Runtime" 오류가 남 |
| Android Studio | ❌ 없음 | `/Applications/Android Studio.app` 없음 |
| Android SDK | ❌ 없음 | `~/Library/Android/sdk` 없음, `ANDROID_HOME` 미설정 |
| adb, emulator, sdkmanager | ❌ 없음 | |
| Gradle | ❌ 없음 | `~/.gradle` 없음. 프로젝트의 Gradle Wrapper가 처음 빌드할 때 내려받음 |
| Kotlin 컴파일러 | ❌ 없음 | 따로 설치할 필요 없음. Gradle 플러그인이 내려받음 |
| Android 에뮬레이터 이미지 / AVD | ❌ 없음 | `~/.android` 없음 |

**Homebrew로 JDK를 설치하면 생기는 문제 (✅ 확인):**
- `openjdk@17`과 `openjdk@21`에는 이 Mac에서 쓸 수 있는 미리 빌드된 파일(bottle)이 **없습니다.** 그래서 설치하면 소스에서 직접 빌드하게 되고, 시간이 오래 걸립니다.
- `temurin@21` cask는 있지만 `.pkg` 설치 파일이라서 **관리자 비밀번호가 필요합니다.**

## 3. Intel Mac 호환성

| 확인할 것 | 결과 | 근거 |
|---|---|---|
| Android Studio 최소 OS | macOS 12 이상 → 26.2는 충족 | 📄 [Install Android Studio](https://developer.android.com/studio/install) |
| Android Studio 최소 CPU | "Apple M1 또는 **6세대 Intel Core 이상**" → 10세대라서 충족 | 📄 같은 페이지 |
| RAM | Android Studio만 쓰면 8 GB, 에뮬레이터까지 쓰면 **16 GB**, 권장 32 GB → **최소치에 딱 맞음** | 📄 같은 페이지 |
| 디스크 | Android Studio만 쓰면 8 GB, 에뮬레이터까지 쓰면 16 GB, 권장 32 GB 이상 → 82 GiB라서 충족 | 📄 같은 페이지 |
| Intel Mac 지원 종료 | "We are phasing out support for Mac with Intel chips" (단계적 종료 예정, **날짜는 나와 있지 않음**) | 📄 같은 페이지 |
| Intel용 설치 파일 | 현재 정식 버전 **Android Studio Rabbit 2 \| 2026.2.2 Patch 3**에 Intel용 "Mac (64-bit)" `.dmg`(1.5 GB)가 아직 있음 | 📄 [Android Studio 다운로드](https://developer.android.com/studio) |
| Intel용 명령줄 도구 | `commandlinetools-mac_x86_64-15859902_latest.zip` (156.3 MB) 있음 | 📄 같은 페이지 |
| 에뮬레이터 하드웨어 가속 | macOS에서는 Hypervisor.Framework를 씀. Intel은 VT-x와 EPT가 필요. HAXM은 macOS 11부터 쓸 수 없음 | 📄 [Emulator acceleration](https://developer.android.com/studio/run/emulator-acceleration) |
| 이 Mac의 가속 가능 여부 | `kern.hv_support = 1`이라서 Hypervisor.framework를 쓸 수 있음. EPT는 Ice Lake CPU 사양상 있는 것으로 보지만 직접 측정하지는 않음 | ✅ / ⚠️ |
| Intel Mac용 에뮬레이터 지원 종료 공지 | 에뮬레이터 릴리스 노트(최신 정식 버전 37.3.10, 2026-11-19)에서 **찾지 못함** | 📄 [Emulator release notes](https://developer.android.com/studio/releases/emulator) |
| x86_64 시스템 이미지 | 에뮬레이터 가속 문서는 x86_64 AVD에 x86/x86_64 이미지를 쓰라고 안내함. **API 36/37용 x86_64 이미지가 실제로 있는지는 설치 후 목록 조회로 확인해야 함** | 📄 / ⚠️ |

**결론:**
- 지금은 Intel Mac에서 Android 개발과 에뮬레이터 실행이 **공식 요구사항 안에 있습니다.**
- 다만 위험이 두 가지 있습니다.
  - RAM이 최소치(16 GB)에 딱 맞습니다.
  - Google이 Intel Mac 지원을 단계적으로 종료하겠다고 밝혔습니다.
- 그래서 무거운 IDE를 띄워 두는 방식보다 가벼운 구성이 유리합니다(5절 참고).

## 4. 필수 도구와 선택 도구

### 필수
| 도구 | 역할 | 비고 |
|---|---|---|
| JDK 17 이상 | Gradle과 Android Gradle Plugin(AGP) 실행 | AGP 9.5의 최소/기본 JDK는 17 📄 [AGP release notes](https://developer.android.com/build/releases/gradle-plugin) |
| Android SDK Command-line Tools | SDK 패키지 설치, 라이선스 동의 | 📄 `sdkmanager`는 "deprecated(더 이상 권장하지 않음)"로 표시되고 새 `android sdk` 명령을 쓰라고 안내함 [sdkmanager](https://developer.android.com/studio/command-line/sdkmanager) |
| SDK Platform 37 (compileSdk) | 컴파일 | Compose 1.12.0부터 compileSdk 37과 AGP 9가 필요함 📄 [Compose compiler](https://developer.android.com/develop/ui/compose/compiler) |
| SDK Build-Tools 36.0.0 이상 | APK 빌드 | AGP 9.5의 최소/기본값 📄 |
| Platform-Tools (`adb`) | 설치, 실행, 스크린샷 | |
| Android Emulator | 실제로 실행해서 검증 | 최신 정식 버전 37.3.10 📄 |
| x86_64 시스템 이미지 1개 | 에뮬레이터용 Android | API 36 권장(아래 8.5절) |
| 인터넷 연결 (빌드 도구용) | Gradle 9.6.0 배포본과 Maven 의존성(google(), mavenCentral())을 처음 한 번 내려받음 | 교통 API 호출은 아님 |

### 선택
| 도구 | 쓰는 경우 |
|---|---|
| Android Studio | IDE, Compose 미리보기, Layout Inspector, GUI로 AVD 관리. 직접 Android Studio를 열어 보고 싶을 때 |
| 실제 Android 기기 | 실제 기기 검증. 이번 범위 밖 |
| Google Play 이미지 | 필요 없음. Play 서비스를 쓰지 않으므로 AOSP나 Google APIs 이미지로 충분함 |

## 5. 설치 방법 비교와 추천

| | A. Android Studio | B. 명령줄 도구 중심 최소 구성 |
|---|---|---|
| 구성 | Android Studio `.dmg`(1.5 GB). JDK(JetBrains Runtime)가 함께 들어 있음 | Temurin JDK `tar.gz`를 사용자 폴더에 풀어 둠 + Command-line Tools(156 MB) + 필요한 SDK 패키지만 |
| JDK | 따로 설치할 필요 없음 | 따로 필요. 관리자 권한 없이 `~/Library/Java/JavaVirtualMachines`에 풀어 둠 |
| 관리자 권한 | `/Applications`로 끌어다 놓기만 함(일반 관리자 계정이면 비밀번호를 묻지 않는 경우가 많음 ⚠️). `~/Applications`에 두면 필요 없음 | 필요 없음 |
| 처음 설정 | 설정 마법사(GUI)에서 사용자가 버튼을 눌러야 함 | Claude가 터미널에서 모두 진행. 라이선스 동의만 사용자 결정 |
| 디스크 (⚠️ 추정) | 약 13–20 GB | 약 9–14 GB |
| 메모리 부담 | IDE만 해도 2–4 GB. 에뮬레이터와 Gradle까지 띄우면 16 GB가 빠듯함 | IDE가 없어서 에뮬레이터와 Gradle에 메모리를 더 쓸 수 있음 |
| 장점 | 공식 기본 경로, Compose 미리보기, GUI 디버깅, 사용자가 직접 열어 볼 수 있음 | 가볍고, 스크립트로 똑같이 다시 만들 수 있고, Claude가 터미널로 일하는 방식에 맞음 |
| 단점 | 무거움. 업데이트가 잦음. GUI 마법사 단계를 자동화하기 어려움 | GUI 도구가 없음. 환경 변수를 직접 관리해야 함. `sdkmanager`가 `android` 명령으로 바뀌는 중이라 명령이 달라질 수 있음 |
| 유지보수 | 업데이트는 Android Studio가 알려 줌 | `scripts/`의 설치 스크립트 한 곳에서 버전을 관리함 |
| 비용 | 무료 | 무료 |

**추천: B(명령줄 도구 중심)를 기본으로 씁니다. Android Studio는 필요할 때 나중에 추가합니다.**
1. RAM 16 GB는 에뮬레이터 최소치입니다. IDE를 띄우지 않으면 에뮬레이터와 Gradle이 더 안정적으로 돕니다.
2. Homebrew로는 JDK를 설치하기 어렵습니다. bottle이 없거나 관리자 권한이 필요합니다. Temurin `tar.gz`를 사용자 폴더에 풀면 **관리자 권한 없이** 해결됩니다.
3. 앞으로 Claude가 터미널에서 빌드, 테스트, 스크린샷을 하는 방식(macOS·iOS와 같음)에 맞습니다.
4. 나중에 Android Studio를 설치해도 같은 SDK 폴더(`~/Library/Android/sdk`)를 함께 쓸 수 있어서 낭비가 없습니다.

Android Studio로 프로젝트를 직접 열어 보고 싶으시면 A를 고르셔도 됩니다. 그때는 별도 JDK가 필요 없고, Android Studio에 들어 있는 JDK로 명령줄 빌드도 합니다.

## 6. 예상 설치 용량과 소요 시간 (⚠️ 추정)

| 구성 요소 | 내려받는 크기 | 설치 후 크기 |
|---|---|---|
| Temurin JDK 21 (B만 해당) | 약 0.2 GB | 약 0.35 GB |
| Command-line Tools | 156 MB 📄 | 약 0.3 GB |
| Platform-Tools + Build-Tools 36 | 약 0.15 GB | 약 0.4 GB |
| SDK Platform 37 | 약 0.1 GB | 약 0.2 GB |
| Emulator 37.x | 약 0.3 GB | 약 0.8 GB |
| x86_64 시스템 이미지 (API 36) | 약 1.5–2 GB | 약 4–6 GB |
| AVD 데이터 (가상 기기 1대) | – | 약 2–6 GB |
| Gradle 배포본 + 의존성 캐시 | 약 0.5–1 GB | 약 1.5–3 GB |
| Android Studio (A만 해당) | 1.5 GB 📄 | 약 3–4 GB |
| **합계 B** | **약 3–4 GB** | **약 9–14 GB** |
| **합계 A** | **약 4.5–5.5 GB** | **약 13–20 GB** |

소요 시간 (네트워크 50–100 Mbps 기준):
- 내려받기와 설치: B는 20–40분, A는 30–60분 (설정 마법사 포함)
- 첫 Gradle 빌드: 5–15분 (의존성 내려받기 포함)
- 에뮬레이터 첫 부팅: 2–5분

설치 후 여유 공간은 약 68–73 GiB가 남을 것으로 예상합니다.

## 7. 예상 비용
- **0원:** Android Studio, SDK, Emulator, Gradle, Kotlin, Temurin JDK는 모두 무료입니다.
- Google Play 개발자 등록(1회 25 USD)은 스토어에 배포할 때만 필요합니다. 이번 범위에는 없습니다.
- 유료 서비스나 클라우드 기기 팜은 쓰지 않습니다.

## 8. Android 프로젝트 구조와 구현 계획

### 8.1 기술 스택 (📄 2026-11-30 기준 최신 정식 버전. 구현 시작할 때 다시 확인)
| 항목 | 버전 | 근거 |
|---|---|---|
| Kotlin | 2.4.21 | 📄 [Kotlin releases](https://kotlinlang.org/docs/releases.html) |
| Compose Compiler | `org.jetbrains.kotlin.plugin.compose` (Kotlin 버전과 같음) | 📄 Compose compiler 문서 |
| AGP | 9.5.x | 📄 Android Studio Rabbit 2는 AGP 7.1–9.5를 지원함 ([about-agp](https://developer.android.com/build/releases/about-agp)) |
| Gradle (Wrapper) | 9.6.0 | 📄 AGP 9.5의 최소값 |
| JDK | 17 이상 (실행은 21, 컴파일 대상은 17) | 📄 AGP 9.5 최소 17 |
| Compose BOM | 2026.11.01 (ui/foundation 1.13.0) | 📄 [BOM mapping](https://developer.android.com/develop/ui/compose/bom/bom-mapping) |
| compileSdk / targetSdk / minSdk | 37 / 36 / 26 | 📄 compileSdk 37은 Compose 1.12+ 요구사항. Play는 2026-08-31부터 targetSdk 36 이상을 요구함([target-sdk](https://developer.android.com/google/play/requirements/target-sdk)). minSdk 26은 아래 설명 참고 |

minSdk 26을 고른 이유:
- `java.time`과 `Europe/Paris` 시간대를 기본 기능만으로 쓸 수 있습니다.
- 가변 폰트 굵기(Pixelify Sans 600)를 쓸 수 있습니다.

라이브러리는 최소한만 씁니다:
- Compose BOM(ui, foundation, ui-tooling-preview)
- `activity-compose`, `lifecycle-viewmodel-compose`
- JSON 읽기: `kotlinx-serialization-json` (JetBrains 공식)
- 테스트: JUnit 4, `androidx.compose.ui:ui-test-junit4`, `androidx.test`

Material 3는 쓰지 않습니다(Concept D는 직접 만든 디자인). 설정 저장에는 Android에 기본으로 있는 `SharedPreferences`를 씁니다(추가 라이브러리 없음).

### 8.2 폴더 구조 (macOS·iOS와 완전히 분리)
```
apps/android/
├── settings.gradle.kts         # include(":core", ":app")
├── build.gradle.kts
├── gradle.properties
├── gradle/libs.versions.toml   # 버전을 한 곳에서 관리
├── gradle/wrapper/             # Gradle Wrapper (jar + properties) 커밋
├── core/                       # 순수 Kotlin/JVM 모듈 (Android 의존성 없음)
│   └── src/main/kotlin/…/core/
│       ├── model/Journey.kt          ← journey.schema.json v1
│       ├── domain/ServiceTime.kt, Rules.kt, HomeStatus.kt
│       ├── data/TransitDataProvider.kt, MockTransitDataProvider.kt (DemoScenario 10종),
│       │       PrimTransitDataProvider.kt (항상 notConfigured를 던지는 빈 구현)
│       ├── l10n/L10n.kt
│       └── settings/UserSettings.kt (저장 방식은 interface)
│   └── src/test/kotlin/        # JVM 단위 테스트 (에뮬레이터 없이 빠르게 실행)
└── app/                        # Android 앱 (Jetpack Compose)
    └── src/main/kotlin/…/app/
        ├── MainActivity.kt, AppModel.kt (DemoClock, 화면 상태)
        ├── theme/ (Palette, Fonts, 가변 폰트 600, 합자 끔)
        ├── mochi/MochiCanvas.kt  ← mochi-v2.js 셀 단위 이식
        ├── home/, route/, settings/ (DemoToolsCard 포함), common/
    └── src/main/res/font/      # pixelify_sans_wght.ttf, press_start_2p.ttf (+ OFL 라이선스)
    └── src/test/               # Robolectric 없이 JVM에서 할 수 있는 테스트
    └── src/androidTest/        # Compose UI 테스트 (에뮬레이터에서 실행)
```
- 패키지 이름(applicationId): `io.github.jesuisj.metropocket.android`
- 빌드 결과물은 Desktop 밖에 둡니다(10절 R1).

### 8.3 화면과 기능 (macOS·iOS와 같은 범위)
- **홈:** Mochi, 말풍선, 카운트다운, 권장 출발, 마지막 경로, 마지막 탑승, 도착, 다음 열차와 탑승 가능 표시, 열차 애니메이션, DEMO 표시
- **경로:** 모든 구간과 시각, 총 소요 시간, 환승 횟수, 총 도보 시간, `+1` 설명
- **설정:** 주소(기기 안에만 저장), 위치 기능 "연결되지 않음", 수동 출발역, FR/EN, 데이터 출처, PRIM "연결되지 않음"
- **Demo 도구:** 설정 아래에 둡니다(iOS와 같은 방식). 시나리오 10종, 시계 일시정지, 시나리오 시각으로 되돌리기
- **Android에 맞춘 부분:**
  - 하단 탭
  - 시스템 막대 영역 처리(edge-to-edge, `WindowInsets`)
  - 키보드가 올라오면 화면 조정(`imePadding`), 키보드가 있을 때 탭 막대 숨김
  - 시스템 글꼴 크기(fontScale) 반영(최대 1.35배, iOS와 같음)
  - 터치 영역 48dp 이상
  - TalkBack 라벨
- **하지 않는 것:** Compact Mode(iOS와 같음), 실제 위치 권한 요청, 주소 검색, PRIM 호출, 네트워크 사용(Manifest에 `INTERNET` 권한을 넣지 않음)
- **Mochi 6개 상태:** IDLE, READY, RUN, DEADLINE_PASSED, MISSED, UNKNOWN. 2프레임 애니메이션을 넣고, 시스템의 "애니메이션 제거" 설정을 존중합니다.

### 8.4 테스트 계획
| 단계 | 내용 | 실행 위치 |
|---|---|---|
| core 단위 테스트 | fixture 10종 checkpoint의 기대값(상태, 남은 분, 권장 출발, +1, 다음 열차 catch)을 Swift와 **같은 데이터로** 검증. 경계값(04:00 서비스일, DST, 내림 처리) 포함 | JVM (`./gradlew :core:test`) |
| 공통 자원 동일성 | 앱이 쓰는 strings, tokens, fixture, 폰트가 `shared/`의 원본과 같은지 | JVM |
| 번역 | FR/EN 키가 같은지, 자리표시자가 같은지, 악센트가 보존되는지 | JVM |
| Mochi 셀 | `mochi-v2-cells.json` 골든 파일과 셀 단위로 일치하는지 | JVM |
| 네트워크 금지 | 소스 정적 검사(`HttpURLConnection`, `OkHttp`, `http(s)://`, `WebView`) + Manifest에 `INTERNET` 권한이 없는지 | JVM |
| UI 테스트 | 탭 이동, FR/EN 전환, Mochi 6개 상태(Demo 도구), 설정 저장 후 앱 다시 실행, 키보드에 입력칸이 가려지지 않는지 (XCUITest 4개와 같은 시나리오, 같은 testTag 이름) | 에뮬레이터 (`connectedAndroidTest`) |
| 스크린샷 | `adb exec-out screencap`과 테스트 캡처. 작은 화면, 큰 글꼴, 애니메이션 프레임, 카운트다운 변화 | 에뮬레이터 |
| 회귀 | Swift 77개, HTML 343개 테스트, iOS/macOS 빌드에 영향이 없는지 | 기존 스크립트 |

### 8.5 에뮬레이터 구성 (⚠️ 설치 후 확정)
- 이미지: `system-images;android-36;google_apis;x86_64` (없으면 `default`). API 37 이미지는 릴리스 노트에 "최소 메모리" 변경이 있어서, 16 GB RAM에서는 API 36을 먼저 씁니다.
- AVD:
  - Pixel 계열 화면 1080×2400(약 411dp)
  - 작은 화면 확인용 360dp 프로필 1개
  - RAM 2 GB, GPU `host`
- 실행: `emulator -avd … -no-snapshot-save`. 화면을 보여 드리는 검수에서는 창을 띄우고, 자동 테스트에서는 `-no-window`를 씁니다.

### 8.6 진행 순서 (TASK 008-B 이후, 승인 후)
1. **설치:**
   - 승인받은 방법(B 권장)으로 JDK, SDK, 이미지를 설치합니다.
   - `scripts/setup-android-env.sh`는 같은 설치를 다시 할 수 있게 하는 스크립트입니다. 관리자 권한 없이, 사용자 폴더에만 설치합니다.
2. **골격:** Gradle 프로젝트, Wrapper, 빈 화면을 만들고 에뮬레이터에서 실행합니다.
3. **core 이식:** Swift `MetroPocketCore`를 Kotlin으로 옮기고, fixture 테스트를 모두 통과시킵니다.
4. **UI:** 테마, 폰트, Mochi, 홈, 경로, 설정, Demo 도구를 만듭니다.
5. **UI 테스트와 스크린샷:** UI 테스트를 돌리고, 스크린샷을 직접 확인해 수정합니다.
6. **마무리:** 문서와 GitHub를 갱신하고, 비밀정보 검사 후 push합니다. 그다음 사용자 검수를 받습니다.

## 9. 기존 프로젝트 자원의 재사용 계획
| 자원 | 재사용 방법 |
|---|---|
| `shared/api-contracts/journey.schema.json` | Kotlin 데이터 클래스를 같은 구조(v1)로 만듭니다. fixture를 읽는 테스트로 일치 여부를 검증합니다 |
| `shared/test-fixtures/*.json` (10종) | 복사하지 않고 Gradle에서 직접 참조합니다(`core`의 test resources와 `app`의 assets를 `../../shared/...`로 지정). 각 checkpoint의 기대값으로 Swift와 같은 결과가 나오는지 검증합니다 |
| `shared/translations/strings.json` | 이 파일을 그대로 읽습니다. Android의 `strings.xml`로 바꾸지 않습니다. 여러 플랫폼이 원본 하나를 쓰고, 앱 언어는 시스템 언어와 별도로 앱 안에서 바꿉니다(macOS·iOS와 같음) |
| `shared/design-tokens/tokens.json` | 색상과 크기를 Kotlin 상수로 옮깁니다. 테스트로 같은 값인지 검증합니다 |
| `design/assets/fonts/*.ttf` + OFL | `res/font`는 소문자 파일 이름만 허용해서 복사가 필요합니다. 복사는 `scripts/sync-shared.sh`를 확장해서 하고, 바이트 동일성 테스트를 함께 둡니다 |
| `design/assets/mochi-v2.js` + `mochi-v2-cells.json` | 셀 좌표를 Kotlin으로 옮기고, 같은 골든 파일로 검증합니다 |
| Swift `MetroPocketCore` (Rules, ServiceTime, HomeStatus) | 알고리즘을 1:1로 옮깁니다. 규칙 문서(PRD/ARCHITECTURE)와 fixture가 기준입니다 |
| iOS UI 구성 (하단 탭, Demo 도구 카드, testTag 이름) | 같은 화면 구성과 같은 식별자(`tab-home`, `scenario-IDLE` 등)를 써서 UI 테스트 시나리오를 그대로 대응시킵니다 |
| `scripts/secret-scan.sh` | 그대로 씁니다. Android용 `.gitignore` 항목(`.gradle/`, `.kotlin/`, `local.properties`, `*.apk`, `*.jks`)은 이미 있습니다 |

## 10. 예상 위험 요소와 해결 방법
| # | 위험 | 영향 | 해결 방법 |
|---|---|---|---|
| R1 | **iCloud Desktop 동기화.** Gradle이 `build/`, `.gradle/`, `.kotlin/`에 수만 개의 파일을 만듦 | iCloud 업로드 부하, 파일 잠금, "이름 2" 복제 파일, 빌드 손상 (iOS에서 서명 실패로 이미 겪음) | ① 빌드 결과물을 Desktop 밖(`~/Library/Caches/metro-pocket/android/`)에 둡니다(`layout.buildDirectory`). ② 빌드 스크립트에서 `--project-cache-dir`로 `.gradle`도 밖에 둡니다. ③ `kotlin.project.persistent.dir`로 `.kotlin`도 밖에 둡니다. ④ 빌드 후 저장소 안에 생성물이 없는지 검사합니다. SDK(`~/Library/Android`), AVD(`~/.android`), Gradle 캐시(`~/.gradle`)는 원래 Desktop 밖에 있습니다. ⑤ 그래도 문제가 생기면 저장소를 Desktop 밖으로 옮기는 방안을 따로 승인받습니다 |
| R2 | RAM 16 GB가 에뮬레이터 최소치 | 에뮬레이터 느림, 메모리 스왑, 테스트가 불안정해질 수 있음 | IDE 없이(B) 진행합니다. AVD RAM 2 GB, Gradle 데몬 힙 2 GB, 병렬 작업을 제한합니다. 다른 큰 앱(Xcode, 시뮬레이터)은 동시에 실행하지 않습니다 |
| R3 | Google의 Intel Mac 지원 단계적 종료 | 앞으로 나오는 Android Studio나 에뮬레이터 버전이 Intel을 지원하지 않을 수 있음 | 설치한 버전을 기록하고 고정합니다. 자동 업데이트는 하지 않습니다. 나중에는 GitHub Actions(Linux)에서 빌드와 단위 테스트를 돌리는 방법이 있습니다(#19) |
| R4 | API 36/37용 x86_64 시스템 이미지가 없을 가능성 | 에뮬레이터 실행 불가 | 설치 직후 `sdkmanager --list`로 확인합니다. 없으면 더 낮은 API(35)의 x86_64 이미지를 씁니다. 그래도 안 되면 보고하고 멈춥니다 |
| R5 | JDK 설치 경로 | Homebrew `openjdk@*`는 bottle이 없어서 소스 빌드(✅ 확인), `temurin` cask는 관리자 비밀번호 필요 | Temurin `tar.gz`를 `~/Library/Java/JavaVirtualMachines`에 풉니다(관리자 권한 없음). 내려받은 파일은 공식 SHA-256으로 검증합니다 |
| R6 | `sdkmanager`가 deprecated, 새 `android sdk` 명령으로 바뀌는 중 | 명령이나 옵션이 달라질 수 있음 | 설치된 도구의 `--help`를 확인하고 실제로 쓰는 명령을 스크립트에 기록합니다 |
| R7 | 처음 빌드할 때 인터넷 필요 (Gradle, Maven) | 오프라인에서는 첫 빌드 불가 | 첫 빌드 뒤에는 `--offline`으로도 빌드됩니다. 앱 자체는 네트워크를 쓰지 않습니다(INTERNET 권한 없음) |
| R8 | Swift와 Kotlin 로직이 서로 달라짐 | 플랫폼마다 다른 막차 결과 | 같은 fixture checkpoint로 두 플랫폼 테스트를 돌립니다. 규칙이 바뀌면 fixture를 먼저 고칩니다 |
| R9 | 가변 폰트와 합자 처리 차이 | "Vérifie"가 합자로 깨지거나 굵기가 다르게 나옴 (macOS에서 겪음) | `FontVariation.weight(600)`과 `fontFeatureSettings = "liga 0, clig 0"`을 쓰고, 스크린샷을 직접 확인합니다 |
| R10 | 디스크 사용률이 이미 92% | 여유 82 GiB에서 약 15 GB 사용 | 설치 전후 용량을 기록합니다. 캐시를 지우는 것은 승인을 받은 뒤에만 합니다 |
| R11 | Android SDK 라이선스 동의 | 동의하지 않으면 SDK를 설치할 수 없음 | **사용자가 동의 여부를 결정합니다.** 승인하시면 `--licenses`로 동의합니다 |

## 11. 공식 참고 자료 (2026-11-30에 읽음)
- Android Studio 설치와 시스템 요구사항: https://developer.android.com/studio/install
- Android Studio 다운로드, 명령줄 도구: https://developer.android.com/studio
- 에뮬레이터 하드웨어 가속: https://developer.android.com/studio/run/emulator-acceleration
- 에뮬레이터 릴리스 노트: https://developer.android.com/studio/releases/emulator
- AGP 릴리스 노트와 호환성: https://developer.android.com/build/releases/gradle-plugin
- AGP와 Android Studio, Gradle 대응표: https://developer.android.com/build/releases/about-agp
- `sdkmanager` (deprecated 안내): https://developer.android.com/studio/command-line/sdkmanager
- Compose Compiler: https://developer.android.com/develop/ui/compose/compiler
- Compose BOM 대응표: https://developer.android.com/develop/ui/compose/bom/bom-mapping
- Google Play 대상 API 요구사항: https://developer.android.com/google/play/requirements/target-sdk
- Kotlin 릴리스: https://kotlinlang.org/docs/releases.html
- Eclipse Temurin (Adoptium): https://adoptium.net/

아직 확인하지 않은 것(⚠️):
- Android Studio에 들어 있는 JDK의 정확한 버전
- API 36/37용 x86_64 이미지가 실제로 있는지와 그 크기
- API 37 에뮬레이터의 최소 메모리 수치
- 이 CPU의 EPT 지원을 직접 측정한 결과

모두 설치 단계에서 확인합니다.

## 12. 사용자 승인이 필요한 항목
1. **설치 방법:** B(명령줄 도구 중심, 권장)와 A(Android Studio) 중 하나를 골라 주세요.
2. **JDK 설치:** Eclipse Temurin JDK 21 `tar.gz`를 `~/Library/Java/JavaVirtualMachines`에 풉니다(관리자 권한 불필요, 약 0.35 GB).
3. **Android SDK 설치:** Command-line Tools, Platform-Tools, Build-Tools, Platform 37, Emulator, x86_64 시스템 이미지 1–2개를 `~/Library/Android/sdk`에 설치합니다(약 7–10 GB).
4. **Android SDK 라이선스 동의:** Google의 Android SDK License Agreement입니다.
5. **AVD(가상 기기) 생성:** 1–2대, `~/.android`에 만듭니다.
6. **Gradle 의존성 내려받기:** 첫 빌드 때 인터넷으로 Gradle과 라이브러리를 내려받아 `~/.gradle`에 캐시합니다.
7. **(선택)** 셸 설정 파일(`~/.zshrc`)에 `JAVA_HOME`/`ANDROID_HOME`을 추가합니다. 승인하지 않으시면 스크립트 안에서만 설정하고 시스템 설정은 바꾸지 않습니다.
8. **(선택)** Android Studio 설치(A를 고르거나, 나중에 IDE로 직접 보고 싶을 때)
9. **(이전 요청)** 375pt iPhone SE 시뮬레이터 기기 추가(iOS, 새로 내려받는 것 없음)

승인 전까지 TASK 008-B(설치와 구현)는 시작하지 않습니다.

---

## 13. TASK 008-B 설치 전 검증 (2026-12-05)

사용자가 고른 방식은 **B(명령줄 도구 중심)**입니다. Android Studio는 설치하지 않습니다.

### 13.1 환경 재확인 (✅ 확인)
TASK 008-A 이후 바뀐 것은 없습니다.
- macOS 26.2, i5-1038NG7, RAM 16 GB, `kern.hv_support=1`
- 디스크 여유 83 GiB
- JDK, Android SDK, Gradle, `~/.android`, `~/.gradle` 모두 없음

### 13.2 x86_64 시스템 이미지 (✅ 공식 SDK 저장소 목록에서 확인)
Google의 공식 SDK 저장소 목록(`dl.google.com/android/repository/…/sys-img2-3.xml`)을 직접 읽어서 확인했습니다.

| 패키지 | 내려받는 크기 |
|---|---|
| `system-images;android-36;default;x86_64` (rev 2, **선택**) | 0.84 GB |
| `system-images;android-37.0;default;x86_64` | 0.91 GB |
| `system-images;android-36;google_apis;x86_64` | 1.90 GB |
| `emulator` 37.3.10 (macOS x64) | 488 MB |
| `platform-tools` 37.0.3 | 17 MB |
| `build-tools;36.0.0` | 79 MB |
| `platforms;android-37.0` | 67 MB |
| `cmdline-tools` 24.0 (macOS x64) | 149 MB |

- **`default` 이미지를 고른 이유:** Google Play 서비스가 없는 AOSP 이미지이고, 이 앱은 Play 서비스를 쓰지 않습니다. 가장 작아서 핫스팟으로 내려받기에도 유리합니다.
- **API 36을 고른 이유:** API 37 에뮬레이터는 최소 메모리 요구가 바뀌었다는 공지가 있어, RAM 16 GB에서는 36을 씁니다.

### 13.3 JDK 17과 21이 섞여 있던 문제 → **JDK 17 하나로 정함**
TASK 008-A 계획서에는 "JDK 21로 실행, 17로 컴파일"이라고 적혀 있었습니다. 이번에 하나로 정리했습니다.
- AGP 9.x의 JDK 최소값과 기본값이 모두 **17**입니다 📄 [AGP](https://developer.android.com/build/releases/gradle-plugin)
- Gradle은 JVM 17–27에서 실행되고, Java 17은 Gradle 7.3부터 지원됩니다 📄 [Gradle compatibility](https://docs.gradle.org/current/userguide/compatibility.html)
- Android 공식 JDK 안내의 toolchain 예시도 17을 씁니다 📄 [JDKs](https://developer.android.com/build/jdks)
- 실행용 JDK와 컴파일 대상을 모두 17로 맞추면, Gradle toolchain이 다른 JDK를 몰래 내려받을 일이 없습니다(핫스팟 데이터 절약).
- 선택한 버전: **Temurin 17.0.21.1+2** (macOS x64 `tar.gz`, 180,911,434 B, SHA-256 `63a1469b…72858`). Adoptium 지원은 최소 2029년 1월까지입니다.
- 21도 쓸 수 있지만, 21을 쓴다고 얻는 이점이 없습니다.

### 13.4 빌드 도구 버전 (공식 호환표가 모두 겹치는 조합)
| 도구 | 버전 | 근거 |
|---|---|---|
| AGP | **9.3.1** | KGP 2.4.20–2.4.21의 AGP 범위가 8.5.2–**9.3.1**입니다 📄 [Kotlin Gradle 호환표](https://kotlinlang.org/docs/gradle-configure-project.html). Google Maven에 실제로 있음 ✅ |
| Gradle | **9.6.1** | AGP 9.3의 최소 Gradle은 9.5.0, KGP 2.4.21의 최대 Gradle은 9.7.0입니다. 9.6 계열의 최신 patch는 9.6.1입니다 📄 [Gradle releases](https://gradle.org/releases/). 140,682,664 B, SHA-256 `9c0f7fae…9e14` ✅ |
| Kotlin / Compose compiler | **2.4.21** | 최신 정식 버전입니다. Compose compiler 플러그인 버전은 Kotlin 버전과 같아야 합니다 📄 |
| Compose BOM | **2026.11.01** | ui/foundation 1.13.0 대응을 공식 표에서 확인했습니다. 2026.12.00은 라이브러리 대응을 확인하지 못해 쓰지 않습니다 |
| activity-compose | 1.13.0 | 최신 정식 버전 📄 |
| compileSdk / targetSdk / minSdk | 37 / 36 / 26 | API 37에는 AGP 9.1.1 이상이 필요합니다 📄. Compose 1.12 이상은 AGP 9와 compileSdk 37을 요구합니다 📄 |

**최신 AGP 9.5.3을 쓰지 않는 이유:** Kotlin 공식 호환표에는 AGP 9.3.1까지만 올라 있습니다. 반면 AGP 문서의 예시는 9.5와 Kotlin 2.4.10을 함께 씁니다. 두 공식 문서가 서로 맞지 않아서, 두 표가 **모두 인정하는** 9.3.1을 골랐습니다. 이 정도 차이는 MVP 기능에 영향이 없습니다.

### 13.5 설치 경로 (모두 iCloud 동기화 밖)
| 항목 | 경로 |
|---|---|
| JDK | `~/Library/Java/JavaVirtualMachines/temurin-17.jdk` (`/usr/libexec/java_home`이 찾는 사용자 폴더, 관리자 권한 불필요) |
| Android SDK | `~/Library/Android/sdk` |
| AVD | `~/.android/avd` |
| Gradle 캐시 | `~/.gradle` |
| 빌드 결과물 | `~/Library/Caches/metro-pocket/android/` |

- 환경 변수는 `.zshrc`에 넣지 않습니다. `scripts/android-env.sh`를 명령마다 불러서 씁니다.

### 13.6 용량 (⚠️ 다운로드는 목록 기준, 설치 용량은 추정)
| 구분 | 다운로드 | 설치 후 |
|---|---|---|
| JDK 17 | 181 MB | 약 0.3 GB |
| cmdline-tools + platform-tools + build-tools + platform 37 | 약 0.31 GB | 약 0.7 GB |
| Emulator | 488 MB | 약 1.1 GB |
| 시스템 이미지 API 36 default | 0.84 GB | 약 2.5–3 GB |
| AVD 1대 (데이터 2 GB, 실제 사용분만큼만 차지) | – | 약 1–3 GB |
| Gradle 9.6.1 | 141 MB | 약 0.3 GB |
| Maven 의존성 (AGP, Kotlin, Compose) | 약 0.3–0.6 GB ⚠️ | 약 0.5–1 GB |
| **합계** | **약 2.3–2.6 GB** | **약 6.5–9.5 GB** |

- Gradle 배포본은 Wrapper 캐시에 미리 넣어 두어 두 번 내려받지 않게 합니다.
- 큰 파일은 하나씩 내려받고, 끊기면 이어받기(`curl -C -`)합니다.
- 내려받은 파일은 공식 SHA-256으로 검증합니다.

## 14. TASK 008-B 설치 결과 (2026-12-05)
설치와 검증 결과, 실제 용량, 재현 방법은 [ANDROID_ENV.md](ANDROID_ENV.md)에 정리했습니다. 계획과 달라진 점:
- compileSdk 37 → **37.1** (Compose 1.13.0 요구, `platforms;android-37.1` 추가)
- 라이선스 동의: `sdkmanager --licenses`가 없어져 `scripts/android-sdk-install.sh`로 사용자가 직접 확인·동의
- Android CLI 사용 기록: 모든 명령에 `--no-metrics`
- AVD: `avdmanager`(pixel_7 프로필, RAM 2 GB, GPU 사용)로 1개만 생성
