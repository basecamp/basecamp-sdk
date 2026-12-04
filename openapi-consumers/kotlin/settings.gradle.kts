// Compiles what fabrikt makes of openapi.json, once per serialization
// library a Kotlin consumer would pick. openapi-consumers/run generates each
// project's src/main (gitignored) before compiling.
rootProject.name = "openapi-consumers"
include("jackson", "kotlinx")

dependencyResolutionManagement {
    repositories { mavenCentral() }
}
pluginManagement {
    repositories { gradlePluginPortal(); mavenCentral() }
}
