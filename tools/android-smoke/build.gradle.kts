// Versions chosen in docs/TASK008_ANDROID_PLAN.md §13 (all official compatibility tables agree):
// AGP 9.3.1 · Gradle 9.6.1 · Kotlin 2.4.21 · JDK 17.
plugins {
    id("com.android.application") version "9.3.1" apply false
    // AGP 9 has built-in Kotlin; declaring KGP here pins the Kotlin version to 2.4.21.
    id("org.jetbrains.kotlin.android") version "2.4.21" apply false
    id("org.jetbrains.kotlin.plugin.compose") version "2.4.21" apply false
}

// Build outputs outside the iCloud-synced Desktop (iCloud file attributes break builds and signing).
val outRoot = System.getenv("METRO_POCKET_ANDROID_BUILD")
    ?: "${System.getProperty("user.home")}/Library/Caches/metro-pocket/android"
allprojects {
    layout.buildDirectory.set(file("$outRoot/android-smoke/${project.path.replace(':', '/')}"))
}
