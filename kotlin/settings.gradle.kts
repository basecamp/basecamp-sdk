rootProject.name = "basecamp-sdk-kotlin"

dependencyResolutionManagement {
    repositories {
        mavenCentral()
    }
}

include(":basecamp-sdk")
project(":basecamp-sdk").projectDir = file("sdk")
// The CIO engine, published apart from the SDK so an app that brings its own
// engine (Android's OkHttp) does not get a second one.
include(":basecamp-sdk-cio")
project(":basecamp-sdk-cio").projectDir = file("cio")
include(":generator")
include(":conformance")
