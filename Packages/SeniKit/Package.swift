// swift-tools-version: 5.10
//
// SeniKit holds everything except the app shell, split by layer:
//   SeniCore        models, storage, pure logic. No SwiftUI. Shared with widgets later.
//   SeniDesign      colors, type, motion, reusable views (status tiles, neon thread…).
//   SeniPresence    on-device status detection → one PresenceEngine. Core only.
//   SeniOnboarding  the onboarding feature. Each new feature gets its own target like this.
//
// Dependency direction only goes downwards: Feature → Design → Core.

import PackageDescription

let package = Package(
    name: "SeniKit",
    defaultLocalization: "tr",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "SeniCore", targets: ["SeniCore"]),
        .library(name: "SeniDesign", targets: ["SeniDesign"]),
        .library(name: "SeniOnboarding", targets: ["SeniOnboarding"]),
        .library(name: "SeniPresence", targets: ["SeniPresence"]),
    ],
    targets: [
        .target(name: "SeniCore"),
        .target(
            name: "SeniDesign",
            dependencies: ["SeniCore"],
            resources: [.process("Resources")]
        ),
        .target(
            name: "SeniOnboarding",
            dependencies: ["SeniCore", "SeniDesign"]
        ),
        // On-device status detection (geofence, motion, Focus, battery, Shortcuts, alarms).
        // Depends on Core only so the widget extension / intents can use it without the design system.
        .target(name: "SeniPresence", dependencies: ["SeniCore"]),
        .testTarget(name: "SeniCoreTests", dependencies: ["SeniCore"]),
    ]
)
