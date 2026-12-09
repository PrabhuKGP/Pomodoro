// swift-tools-version: 6.1
import PackageDescription

let package = Package(
    name: "PomodoroMac",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "PomodoroCore",
            targets: ["PomodoroCore"]
        ),
        .executable(
            name: "PomodoroApp",
            targets: ["PomodoroApp"]
        )
    ],
    targets: [
        .target(
            name: "PomodoroCore",
            path: "Sources/PomodoroCore"
        ),
        .executableTarget(
            name: "PomodoroApp",
            dependencies: ["PomodoroCore"],
            path: "Sources/PomodoroApp"
        ),
        .testTarget(
            name: "PomodoroCoreTests",
            dependencies: ["PomodoroCore"],
            path: "Tests/PomodoroCoreTests"
        )
    ]
)
