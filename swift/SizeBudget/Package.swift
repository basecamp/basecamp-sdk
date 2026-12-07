// swift-tools-version: 6.0
// The one-operation app the size budget measures (scripts/check-swift-size-budget).
// It links one service product, the way an app that imports only what it uses
// does, so its size is BasecampSDKCore plus one service: the number that grows
// when a change drags a service's models into core.
//
// Depends on the root distribution manifest, as conformance/runner/swift does
// and for the same package-identity reason.
import PackageDescription

let package = Package(
    name: "SwiftSizeBudget",
    platforms: [.iOS(.v17)],
    products: [
        .executable(name: "OneOperation", targets: ["OneOperation"]),
        // A second product so Xcode gives each target its own scheme.
        .executable(name: "NoSDK", targets: ["NoSDK"]),
    ],
    dependencies: [
        .package(name: "Basecamp", path: "../.."),
    ],
    targets: [
        .executableTarget(
            name: "OneOperation",
            dependencies: [.product(name: "BasecampBookmarks", package: "Basecamp")],
            path: "Sources/OneOperation"
        ),
        .executableTarget(name: "NoSDK", path: "Sources/NoSDK"),
    ]
)
