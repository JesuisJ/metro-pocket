// swift-tools-version:6.0
// Métro Pocket — macOS native app (Swift + SwiftUI). No WebView, no cross-platform UI.
// MetroPocketCore has no UI and is meant to be reused by the iOS app.
import PackageDescription

let package = Package(
    name: "MetroPocket",
    defaultLocalization: "fr",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "MetroPocket", targets: ["MetroPocketMac"]),
        .library(name: "MetroPocketCore", targets: ["MetroPocketCore"]),
    ],
    targets: [
        .target(
            name: "MetroPocketCore",
            resources: [.copy("Resources/fixtures"), .copy("Resources/translations"), .copy("Resources/tokens")]
        ),
        .target(
            name: "MetroPocketUI",
            dependencies: ["MetroPocketCore"],
            resources: [.copy("Resources/Fonts")]
        ),
        .executableTarget(name: "MetroPocketMac", dependencies: ["MetroPocketCore", "MetroPocketUI"]),
        // Offscreen renderer used for review snapshots (not shipped in the .app).
        .executableTarget(name: "MetroPocketSnapshots", dependencies: ["MetroPocketCore", "MetroPocketUI"]),
        .testTarget(name: "MetroPocketCoreTests", dependencies: ["MetroPocketCore"]),
        .testTarget(name: "MetroPocketUITests", dependencies: ["MetroPocketCore", "MetroPocketUI"]),
    ],
    swiftLanguageModes: [.v5]
)
