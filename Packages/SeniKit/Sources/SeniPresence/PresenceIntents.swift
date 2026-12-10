#if os(iOS)
import AppIntents
import SeniCore

/// Lets the app target pull these intents into its App Intents metadata.
public struct SeniPresenceIntents: AppIntentsPackage {}

// MARK: Shortcuts / Siri: no permission needed, works as the fallback for everything.

public struct ImHomeIntent: AppIntent {
    public static let title: LocalizedStringResource = "Evdeyim"
    public static let description = IntentDescription("seni'de durumunu \"Evde\" yapar.")
    public static let openAppWhenRun = false
    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult & ProvidesDialog {
        PresenceEngine.shared.setManual(.home)
        return .result(dialog: "Tamam, evdesin.")
    }
}

public struct ImOutIntent: AppIntent {
    public static let title: LocalizedStringResource = "Dışarıdayım"
    public static let description = IntentDescription("seni'de durumunu \"Dışarıda\" yapar.")
    public static let openAppWhenRun = false
    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult & ProvidesDialog {
        PresenceEngine.shared.setManual(.out)
        return .result(dialog: "Tamam, dışarıdasın.")
    }
}

public struct WokeUpIntent: AppIntent {
    public static let title: LocalizedStringResource = "Uyandım"
    public static let description = IntentDescription("seni'de \"Uyuyor\" durumunu bitirir.")
    public static let openAppWhenRun = false
    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult & ProvidesDialog {
        PresenceEngine.shared.markAwake()
        return .result(dialog: "Günaydın.")
    }
}

// MARK: Focus Filter
// Lives in the app target (App/Sources/SeniFocusFilter.swift): Settings › Focus › Add Filter
// didn't list seni while the filter was defined here in the package (Kaan 2026-12-10).

#endif
