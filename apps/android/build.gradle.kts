// Métro Pocket for Android (Kotlin + Jetpack Compose, native). Versions validated in TASK 008-B
// (docs/ANDROID_ENV.md): AGP 9.3.1 · Gradle 9.6.1 · Kotlin 2.4.21 · JDK 17 · Compose BOM 2026.11.01.
plugins {
    id("com.android.application") version "9.3.1" apply false
    id("org.jetbrains.kotlin.android") version "2.4.21" apply false
    id("org.jetbrains.kotlin.jvm") version "2.4.21" apply false
    id("org.jetbrains.kotlin.plugin.compose") version "2.4.21" apply false
}

// Build outputs outside the iCloud-synced Desktop (iCloud file attributes break builds and signing).
val outRoot = System.getenv("METRO_POCKET_ANDROID_BUILD")
    ?: "${System.getProperty("user.home")}/Library/Caches/metro-pocket/android"
allprojects {
    layout.buildDirectory.set(file("$outRoot/metro-pocket/${project.path.replace(':', '/')}"))
}
