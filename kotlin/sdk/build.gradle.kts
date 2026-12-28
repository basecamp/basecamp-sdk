import java.util.zip.ZipFile
import org.jetbrains.kotlin.gradle.dsl.JvmTarget

plugins {
    alias(libs.plugins.kotlin.multiplatform)
    alias(libs.plugins.kotlin.serialization)
    `maven-publish`
}

group = "com.basecamp"
version = "0.64.1"

kotlin {
    jvm {
        // Java 17 bytecode whatever JDK runs the build: the floor Android apps
        // on Basecamp's core-android build for, and a consumer cannot inline
        // code compiled for a newer target than its own.
        compilerOptions {
            jvmTarget.set(JvmTarget.JVM_17)
        }
        // Enforce the zero-generator-origin-deprecation-warning invariant (#406):
        // the generated common+jvm main sources compile with all warnings
        // (including DEPRECATION) promoted to errors. The generic
        // ModelEmitter/ServiceEmitter @Suppress("DEPRECATION") annotations must
        // hold for this to pass; a regression (e.g. a new deprecated-type
        // reference without suppression) then fails the build.
        compilations.named("main") {
            compileTaskProvider.configure {
                compilerOptions {
                    allWarningsAsErrors.set(true)
                }
            }
        }
    }

    sourceSets {
        commonMain.dependencies {
            // The Ktor client API only, and no engine (see checkNoBundledEngine
            // below): an Android app brings OkHttp, a JVM app brings CIO through
            // basecamp-sdk-cio (kotlin/cio) or any other Ktor engine.
            api(libs.ktor.client.core)
            // Ktor's modules don't align with each other: without this, an app
            // on an older Ktor resolves ktor-client-core to ours and keeps its
            // own engine (ktor-client-okhttp) at its older version, a mixed
            // Ktor. The BOM's constraints raise every io.ktor module in the
            // app's graph to at least our version: a shared floor, not an
            // alignment above it (an app upgrading Ktor brings its own BOM,
            // as the README says). kotlinx.serialization and
            // coroutines align through their own BOMs already.
            api(project.dependencies.platform(libs.ktor.bom))
            api(libs.kotlinx.serialization.json)
            // No date library (SPEC.md §10, Date/Time Fields): `format: date`
            // is the SDK's own com.basecamp.sdk.CalendarDate and `format:
            // date-time` the stdlib's kotlin.time.Instant, both of which
            // convert to java.time on the JVM. Keep it that way: a date
            // library here becomes every app's dependency.
            implementation(libs.kotlinx.coroutines.core)
        }
        commonTest.dependencies {
            implementation(kotlin("test"))
            implementation(libs.ktor.client.mock)
            implementation(libs.kotlinx.coroutines.test)
        }
        jvmTest.dependencies {
            implementation(libs.junit.jupiter)
            // A real engine for the tests that need a socket
            // (TransportErrorProjectionJvmTest). Test-only: the published
            // artifact carries none, and jvmTestNoEngine below runs without it.
            implementation(libs.ktor.client.cio)
            // Compiles ExecutorConformanceOkHttpTest, which only
            // jvmTestOkHttp below runs: on jvmTest's runtime it would be a
            // second engine, and which one an engine-less client picks would
            // turn on ServiceLoader order.
            compileOnly(libs.ktor.client.okhttp)
            // Drives the deprecation diagnostic fixture (#406): compiles source
            // snippets against the SDK classpath at test time and asserts the
            // compiler's diagnostics, rather than just "it compiles".
            implementation("org.jetbrains.kotlin:kotlin-compiler-embeddable:${libs.versions.kotlin.get()}")
        }
    }
}

tasks.withType<Test> {
    useJUnitPlatform()
}

tasks.withType<JavaCompile>().configureEach {
    options.release.set(17)
}

// The tests that need a classpath with no Ktor engine on it, which jvmTest
// cannot give them: it carries CIO for the socket tests.
val noEngineTests = "com.basecamp.sdk.NoBundledEngineTest"

// The tests that need OkHttp, as an Android app has it (*OkHttpTest), which
// jvmTest leaves out: see jvmTestOkHttp.
val okHttpTests = "com.basecamp.sdk.*OkHttpTest"

// Left out of the class scan, not only filtered by name: JUnit's discovery
// loads every scanned class, and without OkHttp these fail to load.
val okHttpTestClasses = "com/basecamp/sdk/**/*OkHttpTest*"

tasks.named<Test>("jvmTest") {
    exclude(okHttpTestClasses)
    filter { excludeTestsMatching(noEngineTests) }
}

// OkHttp's engine and the jars it needs beyond jvmTest's, and what the README
// samples need: Ktor's Auth plugin and the serialization compiler plugin.
// Resolved as jvmTest's runtime classpath is.
val okHttpTestRuntime by configurations.creating {
    isCanBeConsumed = false
    val runtime = configurations.getByName("jvmTestRuntimeClasspath").attributes
    attributes {
        runtime.keySet().forEach { key ->
            @Suppress("UNCHECKED_CAST")
            attribute(key as Attribute<Any>, runtime.getAttribute(key)!!)
        }
    }
}

dependencies {
    okHttpTestRuntime(libs.ktor.client.okhttp)
    okHttpTestRuntime(libs.ktor.client.auth)
    okHttpTestRuntime("org.jetbrains.kotlin:kotlin-serialization-compiler-plugin-embeddable:${libs.versions.kotlin.get()}")
}

// Runs the OkHttp tests on jvmTest's classpath plus OkHttp: only
// the jars named here are added, so every jar jvmTest already has stays at its
// version, and each test builds its client on the OkHttp engine by name.
val jvmTestOkHttp by tasks.registering(Test::class) {
    description = "Runs the tests that need the OkHttp engine, the README samples and the executor conformance suite over its cache among them."
    group = "verification"
    val jvmTest = tasks.named<Test>("jvmTest").get()
    testClassesDirs = jvmTest.testClassesDirs
    classpath = jvmTest.classpath + okHttpTestRuntime.filter { jar ->
        listOf("ktor-client-okhttp", "ktor-client-auth", "okhttp", "okio", "kotlin-serialization-compiler-plugin")
            .any { jar.name.startsWith(it) }
    }
    include(okHttpTestClasses)
    // ReadmeSamplesOkHttpTest reads these.
    inputs.files(rootProject.file("../README.md"), rootProject.file("README.md"))
}

// Runs NoBundledEngineTest on jvmTest's classpath less the CIO engine, which is
// what a consumer of basecamp-sdk alone has. The test first asserts Ktor's own
// engine lookup finds nothing, so an engine reaching this classpath some other
// way fails it rather than letting it pass for the wrong reason.
val jvmTestNoEngine by tasks.registering(Test::class) {
    description = "Runs the no-engine tests on a classpath without a Ktor engine."
    group = "verification"
    val jvmTest = tasks.named<Test>("jvmTest").get()
    testClassesDirs = jvmTest.testClassesDirs
    classpath = jvmTest.classpath.filter { !it.name.startsWith("ktor-client-cio") }
    exclude(okHttpTestClasses)
    filter { includeTestsMatching(noEngineTests) }
}

// basecamp-sdk must reach its consumers without a Ktor engine, so an Android
// app on OkHttp doesn't carry CIO as a second HTTP stack beside it. This reads
// what the published JVM variant would put on a consumer's runtime classpath and
// fails if any jar on it registers an engine, by the same service entry Ktor
// looks up, so it holds for an engine of any name, arriving by any path.
val checkNoBundledEngine by tasks.registering {
    description = "Fails if the SDK's JVM runtime classpath carries a Ktor engine."
    group = "verification"
    val runtime = configurations.named("jvmRuntimeClasspath")
    inputs.files(runtime)
    doLast {
        val engines = runtime.get().files.filter { jar ->
            jar.isFile && ZipFile(jar).use {
                it.getEntry("META-INF/services/io.ktor.client.HttpClientEngineContainer") != null
            }
        }
        check(engines.isEmpty()) {
            "basecamp-sdk's runtime classpath carries a Ktor engine: ${engines.map { it.name }}. " +
                "Engines belong in basecamp-sdk-cio (kotlin/cio) or the application."
        }
    }
}

tasks.named("check") {
    dependsOn(jvmTestNoEngine, jvmTestOkHttp, checkNoBundledEngine)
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
