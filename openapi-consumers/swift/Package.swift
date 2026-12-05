// swift-tools-version:5.9
//
// Compiles what swift-openapi-generator makes of openapi.json, as a consumer
// would: Types (types only) and TypesClient (types and client), each generated
// by openapi-consumers/run, which owns the generated sources (gitignored).
// The tests prove an open enum decodes a value this spec does not list.
import PackageDescription

let package = Package(
    name: "OpenAPIConsumers",
    platforms: [.macOS(.v13)],
    dependencies: [
        .package(url: "https://github.com/apple/swift-openapi-generator", exact: "1.14.4"),
        .package(url: "https://github.com/apple/swift-openapi-runtime", exact: "1.13.4"),
    ],
    targets: [
        .target(name: "Types", dependencies: [.product(name: "OpenAPIRuntime", package: "swift-openapi-runtime")]),
        .target(name: "TypesClient", dependencies: [.product(name: "OpenAPIRuntime", package: "swift-openapi-runtime")]),
        .testTarget(
            name: "TypesTests",
            dependencies: ["Types", .product(name: "OpenAPIRuntime", package: "swift-openapi-runtime")],
            exclude: ["Fixtures"]
        ),
    ]
)
