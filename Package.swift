// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "TetherKeeper",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "TetherCore", targets: ["TetherCore"]),
        .executable(name: "tetherkeeper-check", targets: ["tetherkeeper-check"]),
        .executable(name: "TetherKeeperApp", targets: ["TetherKeeperApp"]),
    ],
    targets: [
        .target(name: "TetherCore"),
        .executableTarget(name: "tetherkeeper-check", dependencies: ["TetherCore"]),
        .executableTarget(name: "TetherKeeperApp", dependencies: ["TetherCore"]),
        .testTarget(name: "TetherCoreTests", dependencies: ["TetherCore"]),
    ]
)
