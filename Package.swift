// swift-tools-version: 6.0
import PackageDescription

var products: [Product] = [
    .executable(name: "peakseek", targets: ["peakseek"]),
]

var targets: [Target] = [
    .target(name: "PeakSeekCore"),
    .executableTarget(
        name: "peakseek",
        dependencies: ["PeakSeekCore"]
    ),
    .testTarget(
        name: "PeakSeekCoreTests",
        dependencies: ["PeakSeekCore"]
    ),
]

// The menu bar app needs AppKit and SwiftUI, so it only builds on macOS.
// The CLI and the core also build on Linux.
#if os(macOS)
products.append(.executable(name: "PeakSeekApp", targets: ["PeakSeekApp"]))
targets.append(
    .executableTarget(
        name: "PeakSeekApp",
        dependencies: ["PeakSeekCore"]
    )
)
#endif

let package = Package(
    name: "PeakSeek",
    platforms: [.macOS(.v14)],
    products: products,
    targets: targets
)
