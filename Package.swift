// swift-tools-version:5.9
import PackageDescription

// build.sh makes the .saver bundles. This package is for the tests and the preview tool.
let package = Package(
    name: "Win31Savers",
    platforms: [.macOS(.v14)],
    targets: [
        // Optimized even for tests, which compare thousands of whole screens.
        .target(name: "Savers", swiftSettings: [.unsafeFlags(["-O"])]),
        .executableTarget(name: "Preview", dependencies: ["Savers"]),
        .executableTarget(name: "Setup", dependencies: ["Savers"]),
        .testTarget(name: "SaversTests", dependencies: ["Savers"]),
    ]
)
