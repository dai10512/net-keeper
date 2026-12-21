// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "NetKeeper",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "NetCore", targets: ["NetCore"]),
        .executable(name: "netkeeper-check", targets: ["netkeeper-check"]),
        .executable(name: "NetKeeperApp", targets: ["NetKeeperApp"]),
    ],
    targets: [
        .target(name: "NetCore"),
        .executableTarget(name: "netkeeper-check", dependencies: ["NetCore"]),
        .executableTarget(name: "NetKeeperApp", dependencies: ["NetCore"]),
        .testTarget(name: "NetCoreTests", dependencies: ["NetCore"]),
    ]
)
