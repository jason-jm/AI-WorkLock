// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "AIWorkLock",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(name: "AIWorkLock", path: "Sources/AIWorkLock"),
        .testTarget(name: "AIWorkLockTests", dependencies: ["AIWorkLock"])
    ]
)
