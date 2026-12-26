// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "AIAwakeLockscreen",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(name: "AIAwakeLockscreen", path: "Sources/AIAwakeLockscreen"),
        .testTarget(name: "AIAwakeLockscreenTests", dependencies: ["AIAwakeLockscreen"])
    ]
)
