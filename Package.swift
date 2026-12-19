// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "TwinTrails",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "TwinTrailsEngine",
            targets: ["TwinTrailsEngine"]
        ),
        .library(
            name: "TwinTrailsAI",
            targets: ["TwinTrailsAI"]
        ),
        .library(
            name: "TwinTrailsUI",
            targets: ["TwinTrailsUI"]
        ),
        .executable(
            name: "TwinTrailsApp",
            targets: ["TwinTrailsApp"]
        ),
        .executable(
            name: "TwinTrailsHeadless",
            targets: ["TwinTrailsHeadless"]
        ),
        .executable(
            name: "TwinTrailsTrainer",
            targets: ["TwinTrailsTrainer"]
        )
    ],
    targets: [
        .target(
            name: "TwinTrailsEngine",
            path: "Sources/TwinTrailsEngine"
        ),
        .target(
            name: "TwinTrailsAI",
            dependencies: ["TwinTrailsEngine"],
            path: "Sources/TwinTrailsAI",
            resources: [
                .copy("Resources/Weights")
            ]
        ),
        .target(
            name: "TwinTrailsUI",
            dependencies: ["TwinTrailsEngine", "TwinTrailsAI"],
            path: "Sources/TwinTrailsUI",
            resources: [
                .copy("Resources/SVG"),
                .copy("Resources/Audio")
            ]
        ),
        .executableTarget(
            name: "TwinTrailsApp",
            dependencies: ["TwinTrailsEngine", "TwinTrailsUI"],
            path: "Sources/TwinTrailsApp"
        ),
        .executableTarget(
            name: "TwinTrailsHeadless",
            dependencies: ["TwinTrailsEngine", "TwinTrailsAI"],
            path: "Sources/TwinTrailsHeadless"
        ),
        .executableTarget(
            name: "TwinTrailsTrainer",
            dependencies: ["TwinTrailsEngine", "TwinTrailsAI"],
            path: "Sources/TwinTrailsTrainer"
        ),
        .testTarget(
            name: "TwinTrailsEngineTests",
            dependencies: ["TwinTrailsEngine"],
            path: "Tests/TwinTrailsEngineTests"
        ),
        .testTarget(
            name: "TwinTrailsAITests",
            dependencies: ["TwinTrailsEngine", "TwinTrailsAI"],
            path: "Tests/TwinTrailsAITests"
        ),
        .testTarget(
            name: "TwinTrailsAppTests",
            dependencies: ["TwinTrailsEngine", "TwinTrailsUI"],
            path: "Tests/TwinTrailsAppTests"
        )
    ]
)
