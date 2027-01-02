// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "BeMod",
    platforms: [
        .iOS(.v16),
        .macOS(.v13)
    ],
    products: [
        .library(name: "BeModCore", targets: ["BeModCore"]),
        .library(
            name: "BeModBootstrap",
            type: .dynamic,
            targets: ["BeModBootstrap", "BeModBootstrapEntry"]
        )
    ],
    targets: [
        .target(name: "BeModCore"),
        .target(
            name: "BeModBootstrap",
            dependencies: ["BeModBootstrapEntry", "BeModCore"]
        ),
        .target(
            name: "BeModBootstrapEntry",
            publicHeadersPath: "include"
        ),
        .testTarget(name: "BeModCoreTests", dependencies: ["BeModCore"]),
        .target(
            name: "BeModHostBridgeTestSupport",
            dependencies: ["BeModBootstrapEntry"],
            path: "Tests/BeModHostBridgeTestSupport",
            publicHeadersPath: "include"
        ),
        .testTarget(
            name: "BeModBootstrapTests",
            dependencies: ["BeModBootstrap", "BeModHostBridgeTestSupport"]
        )
    ]
)
