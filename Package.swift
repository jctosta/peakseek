// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "PeakSeek",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "PeakSeekCore", targets: ["PeakSeekCore"]),
        .executable(name: "peakseek", targets: ["peakseek"]),
        .executable(name: "PeakSeekApp", targets: ["PeakSeekApp"]),
    ],
    targets: [
        .target(
            name: "PeakSeekCore",
            resources: [.copy("Resources/holidays")]
        ),
        .executableTarget(
            name: "peakseek",
            dependencies: ["PeakSeekCore"]
        ),
        .executableTarget(
            name: "PeakSeekApp",
            dependencies: ["PeakSeekCore"]
        ),
        .testTarget(
            name: "PeakSeekCoreTests",
            dependencies: ["PeakSeekCore"]
        ),
    ]
)
