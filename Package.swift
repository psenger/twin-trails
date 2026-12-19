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
            name: "TwinTrailsUI",
            targets: ["TwinTrailsUI"]
        ),
        .executable(
            name: "TwinTrailsApp",
            targets: ["TwinTrailsApp"]
        )
    ],
    targets: [
        .target(
            name: "TwinTrailsEngine",
            path: "Sources/TwinTrailsEngine"
        ),
        .target(
            name: "TwinTrailsUI",
            dependencies: ["TwinTrailsEngine"],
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
        .testTarget(
            name: "TwinTrailsEngineTests",
            dependencies: ["TwinTrailsEngine"],
            path: "Tests/TwinTrailsEngineTests"
        ),
        .testTarget(
            name: "TwinTrailsAppTests",
            dependencies: ["TwinTrailsEngine", "TwinTrailsUI"],
            path: "Tests/TwinTrailsAppTests"
        )
    ]
)
