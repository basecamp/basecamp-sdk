plugins {
    kotlin("jvm")
    kotlin("plugin.serialization")
}

dependencies {
    implementation("org.jetbrains.kotlinx:kotlinx-serialization-json:1.13.0")
    // fabrikt annotates models with Bean Validation whichever serializer it targets.
    implementation("jakarta.validation:jakarta.validation-api:3.1.1")
    // and kotlinx-datetime for dates.
    implementation("org.jetbrains.kotlinx:kotlinx-datetime:0.7.1")
}

kotlin {
    jvmToolchain(17)
    // fabrikt's kotlinx models use kotlin.time.Instant, which a consumer opts into.
    compilerOptions { optIn.add("kotlin.time.ExperimentalTime") }
}
