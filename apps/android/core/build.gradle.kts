// Pure Kotlin/JVM module: business rules shared by the app and the JVM unit tests (no Android dependency).
plugins {
    id("org.jetbrains.kotlin.jvm")
}

kotlin {
    jvmToolchain(17)
}

dependencies {
    testImplementation("junit:junit:4.13.2")
}

tasks.test {
    // Tests read the shared/ source of truth directly (fixtures, schema, strings, tokens, Mochi golden).
    systemProperty("repoRoot", rootDir.parentFile.parentFile.absolutePath)
    testLogging { events("failed"); exceptionFormat = org.gradle.api.tasks.testing.logging.TestExceptionFormat.FULL }
}
