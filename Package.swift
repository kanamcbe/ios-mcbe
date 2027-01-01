// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "BeMod",
    platforms: [
        .iOS(.v16),
        .macOS(.v13)
    ],
    products: [
        .library(name: "BeModCore", targets: ["BeModCore"])
    ],
    targets: [
        .target(name: "BeModCore"),
        .testTarget(name: "BeModCoreTests", dependencies: ["BeModCore"])
    ]
)
