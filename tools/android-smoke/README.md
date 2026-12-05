# android-smoke

TASK 008-B 개발 환경 검증용 최소 앱입니다(Kotlin + Jetpack Compose). **Métro Pocket Android MVP가 아닙니다.**
SDK, JDK, Gradle, 에뮬레이터가 제대로 동작하는지만 확인합니다. 네트워크 권한이 없고, 실제 데이터도 쓰지 않습니다.

```sh
sh scripts/android-smoke.sh build    # APK 빌드 (빌드 결과물: ~/Library/Caches/metro-pocket/android/)
sh scripts/android-smoke.sh run      # 실행 중인 에뮬레이터에 설치하고 실행
```
