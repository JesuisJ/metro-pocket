import com.android.build.api.variant.ApplicationAndroidComponentsExtension
import java.io.File

plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.plugin.compose")
}

android {
    namespace = "io.github.jesuisj.metropocket.android"
    // Compose 1.13 (BOM 2026.11.01) requires compileSdk 37.1 (found in TASK 008-B).
    compileSdk {
        version = release(37) { minorApiLevel = 1 }
    }
    defaultConfig {
        applicationId = "io.github.jesuisj.metropocket.android"
        minSdk = 26
        targetSdk = 36
        versionCode = 1
        versionName = "0.1.0-demo"
        testInstrumentationRunner = "androidx.test.runner.AndroidJUnitRunner"
    }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    buildFeatures { compose = true }
    // Shared JSON / fonts must stay byte-identical to shared/ (checked by scripts/test-android.sh).
    androidResources { noCompress += listOf("json", "ttf", "txt") }
}

/**
 * Copies the single source of truth (shared/ + design/assets/fonts) into generated assets at build time.
 * Nothing is duplicated in the repository; the output lives in the build dir outside iCloud.
 */
abstract class SharedAssetsTask : DefaultTask() {
    @get:InputDirectory abstract val sharedDir: DirectoryProperty
    @get:InputDirectory abstract val fontsDir: DirectoryProperty
    @get:OutputDirectory abstract val outputDir: DirectoryProperty

    @TaskAction fun copy() {
        val out = outputDir.get().asFile
        out.deleteRecursively()
        val shared = sharedDir.get().asFile
        fun put(src: File, rel: String) = src.copyTo(File(out, rel), overwrite = true)
        shared.resolve("test-fixtures").listFiles { f -> f.extension == "json" }!!.forEach { put(it, "fixtures/${it.name}") }
        put(shared.resolve("translations/strings.json"), "translations/strings.json")
        put(shared.resolve("design-tokens/tokens.json"), "tokens/tokens.json")
        fontsDir.get().asFile.listFiles { f -> f.extension == "ttf" || f.name.startsWith("OFL-") }!!
            .forEach { put(it, "fonts/${it.name}") }
    }
}

val repoRoot = rootDir.parentFile.parentFile
val sharedAssets = tasks.register<SharedAssetsTask>("sharedAssets") {
    sharedDir.set(repoRoot.resolve("shared"))
    fontsDir.set(repoRoot.resolve("design/assets/fonts"))
    outputDir.set(layout.buildDirectory.dir("generated/sharedAssets"))
}
extensions.getByType(ApplicationAndroidComponentsExtension::class.java).onVariants { variant ->
    variant.sources.assets?.addGeneratedSourceDirectory(sharedAssets, SharedAssetsTask::outputDir)
}

dependencies {
    implementation(project(":core"))
    val bom = platform("androidx.compose:compose-bom:2026.11.01")
    implementation(bom)
    implementation("androidx.compose.ui:ui")
    implementation("androidx.compose.foundation:foundation")
    implementation("androidx.activity:activity-compose:1.13.0")

    androidTestImplementation(bom)
    androidTestImplementation("androidx.compose.ui:ui-test-junit4")
    androidTestImplementation("androidx.test:runner:1.7.0")
    androidTestImplementation("androidx.test.ext:junit:1.3.0")
}
