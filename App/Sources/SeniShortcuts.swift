import AppIntents
import SeniPresence

/// Pulls SeniPresence's intents (Focus Filter, Shortcuts, alarm stop) into the app's metadata.
struct SeniAppIntents: AppIntentsPackage {
    static var includedPackages: [any AppIntentsPackage.Type] { [SeniPresenceIntents.self] }
}

/// Ready-made Shortcuts / Siri phrases. Must live in the app target.
struct SeniShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: ImHomeIntent(),
            phrases: ["\(.applicationName) evdeyim", "\(.applicationName)'de evdeyim"],
            shortTitle: "Evdeyim",
            systemImageName: "house"
        )
        AppShortcut(
            intent: ImOutIntent(),
            phrases: ["\(.applicationName) dışarıdayım", "\(.applicationName)'de dışarıdayım"],
            shortTitle: "Dışarıdayım",
            systemImageName: "figure.walk"
        )
        AppShortcut(
            intent: WokeUpIntent(),
            phrases: ["\(.applicationName) uyandım", "\(.applicationName)'de uyandım"],
            shortTitle: "Uyandım",
            systemImageName: "sun.max"
        )
    }
}
