// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "TetherKeeper",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "TetherCore", targets: ["TetherCore"]),
        .executable(name: "tetherkeeper-check", targets: ["tetherkeeper-check"]),
    ],
    targets: [
        .target(name: "TetherCore"),
        .executableTarget(name: "tetherkeeper-check", dependencies: ["TetherCore"]),
        .testTarget(name: "TetherCoreTests", dependencies: ["TetherCore"]),
    ]
)
