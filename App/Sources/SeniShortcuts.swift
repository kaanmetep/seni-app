import AppIntents
import SeniPresence

// No AppIntentsPackage here (Kaan 2026-12-10): the build already merges SeniPresence's intents into
// the app's metadata, and the extra "includes" entry pointed iOS at a package metadata bundle that
// doesn't exist, so it threw the app's whole definition away ("Failed to load a definition for
// app.getseni.ios"): no Focus filter in Settings.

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
