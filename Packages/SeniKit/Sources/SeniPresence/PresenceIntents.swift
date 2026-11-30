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

public enum FocusStatusOption: String, AppEnum {
    case sleep, work

    public static let typeDisplayRepresentation: TypeDisplayRepresentation = "Durum"
    public static let caseDisplayRepresentations: [FocusStatusOption: DisplayRepresentation] = [
        .sleep: "Uyuyor",
        .work: "Çalışıyor",
    ]

    var mode: PresenceSignals.FocusMode {
        switch self {
        case .sleep: .sleep
        case .work: .work
        }
    }
}

/// Added by the user in Settings → Focus → (Uyku / İş) → Focus Filters → seni.
/// iOS calls `perform()` when that Focus turns on, and again with an empty parameter when it
/// turns off. seni never learns which other Focus modes exist or are on.
public struct SeniFocusFilter: SetFocusFilterIntent {
    public static let title: LocalizedStringResource = "seni durumu"
    public static let description = IntentDescription("Bu odak açıkken seni'de görünen durumun.")

    @Parameter(title: "Durum")
    public var status: FocusStatusOption?

    public var displayRepresentation: DisplayRepresentation {
        switch status {
        case .sleep: "Uyuyor"
        case .work: "Çalışıyor"
        case nil: "Durum seç"
        }
    }

    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult {
        PresenceEngine.shared.focusChanged(status?.mode ?? .off)
        return .result()
    }
}
#endif
