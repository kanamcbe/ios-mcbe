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
            dependencies: ["BeModBootstrapEntry"],
            linkerSettings: [
                .unsafeFlags([
                    "-Xlinker", "-install_name",
                    "-Xlinker", "@rpath/BeModBootstrap.framework/BeModBootstrap"
                ], .when(platforms: [.iOS]))
            ]
        ),
        .target(
            name: "BeModBootstrapEntry",
            publicHeadersPath: "include"
        ),
        .testTarget(name: "BeModCoreTests", dependencies: ["BeModCore"]),
        .testTarget(name: "BeModBootstrapTests", dependencies: ["BeModBootstrap"])
    ]
)
