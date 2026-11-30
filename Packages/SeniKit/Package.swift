// swift-tools-version: 5.10
//
// SeniKit holds everything except the app shell, split by layer:
//   SeniCore        models, storage, pure logic. No SwiftUI. Shared with widgets later.
//   SeniDesign      colors, type, motion, reusable views (status tiles, neon thread…).
//   SeniPresence    on-device status detection → one PresenceEngine. Core only.
//   SeniCloud       the Supabase client (auth, RPCs, snapshot cache shared with widgets). Core only.
//   SeniStore       StoreKit 2 subscriptions (hard paywall). No other deps.
//   SeniOnboarding  the onboarding feature. Each new feature gets its own target like this.
//   SeniPaywall     the paywall screen (used by onboarding through injection, and by the app lock).
//   SeniHome        the app after onboarding: home, status, trackers, settings.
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
        .library(name: "SeniCloud", targets: ["SeniCloud"]),
        .library(name: "SeniStore", targets: ["SeniStore"]),
        .library(name: "SeniPaywall", targets: ["SeniPaywall"]),
        .library(name: "SeniHome", targets: ["SeniHome"]),
    ],
    targets: [
        .target(name: "SeniCore"),
        .target(
            name: "SeniDesign",
            dependencies: ["SeniCore"],
            resources: [.process("Resources")]
        ),
        .target(name: "SeniCloud", dependencies: ["SeniCore"]),
        .target(name: "SeniStore"),
        .target(
            name: "SeniOnboarding",
            dependencies: ["SeniCore", "SeniDesign", "SeniCloud"]
        ),
        .target(name: "SeniPaywall", dependencies: ["SeniCore", "SeniDesign", "SeniStore"]),
        .target(name: "SeniHome", dependencies: ["SeniCore", "SeniDesign", "SeniCloud", "SeniStore", "SeniPresence"]),
        // On-device status detection (geofence, motion, Focus, battery, Shortcuts, alarms).
        // Depends on Core only so the widget extension / intents can use it without the design system.
        .target(name: "SeniPresence", dependencies: ["SeniCore"]),
        .testTarget(name: "SeniCoreTests", dependencies: ["SeniCore", "SeniCloud"]),
    ]
)
