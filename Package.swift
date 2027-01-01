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
        .library(name: "BeModBootstrap", type: .dynamic, targets: ["BeModBootstrap"])
    ],
    targets: [
        .target(name: "BeModCore"),
        .target(name: "BeModBootstrap"),
        .testTarget(name: "BeModCoreTests", dependencies: ["BeModCore"]),
        .testTarget(name: "BeModBootstrapTests", dependencies: ["BeModBootstrap"])
    ]
)
