import org.jetbrains.kotlin.gradle.dsl.JvmTarget

// com.basecamp:basecamp-sdk-cio: basecamp-sdk plus Ktor's CIO engine, for a JVM
// application with no engine of its own. It carries no code. Ktor finds CIO by
// its service entry, so `BasecampClient { accessToken(...) }` works as it did
// when the SDK bundled the engine. An app that brings its own engine (Android's
// OkHttp) depends on basecamp-sdk alone.
plugins {
    alias(libs.plugins.kotlin.multiplatform)
    `maven-publish`
}

// One version for both artifacts, read from the SDK's build file, which is the
// file make bump writes and the release workflow checks against the tag.
evaluationDependsOn(":basecamp-sdk")
group = "com.basecamp"
version = project(":basecamp-sdk").version

kotlin {
    jvm {
        // The same bytecode target as basecamp-sdk (see sdk/build.gradle.kts).
        compilerOptions {
            jvmTarget.set(JvmTarget.JVM_17)
        }
    }

    sourceSets {
        commonMain.dependencies {
            api(project(":basecamp-sdk"))
        }
        jvmMain.dependencies {
            // api: a caller tuning the engine writes `engine = CIO.create { ... }`.
            // Its Ktor floor is above basecamp-sdk's (libs.versions.toml says
            // why), and the BOM raises the app's other Ktor modules with it.
            api(project.dependencies.platform(libs.ktor.cio.bom))
            api(libs.ktor.cio.engine)
        }
        jvmTest.dependencies {
            implementation(kotlin("test"))
            implementation(libs.junit.jupiter)
            implementation(libs.kotlinx.coroutines.core)
        }
    }
}

tasks.withType<Test> {
    useJUnitPlatform()
}

tasks.withType<JavaCompile>().configureEach {
    options.release.set(17)
}

publishing {
    repositories {
        maven {
            name = "GitHubPackages"
            url = uri("https://maven.pkg.github.com/basecamp/basecamp-sdk")
            credentials {
                username = System.getenv("GITHUB_USER") ?: "x-access-token"
                password = System.getenv("GITHUB_ACCESS_TOKEN") ?: ""
            }
        }
    }
}
