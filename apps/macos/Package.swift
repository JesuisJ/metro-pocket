// swift-tools-version:6.0
// Métro Pocket — macOS native app (Swift + SwiftUI). No WebView, no cross-platform UI.
// MetroPocketCore (logic) and MetroPocketUI (SwiftUI) are also used by apps/ios.
import PackageDescription

let package = Package(
    name: "MetroPocket",
    defaultLocalization: "fr",
    platforms: [.macOS(.v14), .iOS(.v17)],
    products: [
        .executable(name: "MetroPocket", targets: ["MetroPocketMac"]),
        .library(name: "MetroPocketCore", targets: ["MetroPocketCore"]),
        // Shared SwiftUI design system + screens, used by the macOS app and the iOS app (apps/ios).
        .library(name: "MetroPocketUI", targets: ["MetroPocketUI"]),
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
