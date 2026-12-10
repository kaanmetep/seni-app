import AppIntents
import SeniCore
import SeniPresence

// The Focus Filter, in the app target itself (Kaan 2026-12-10: defined in the SeniPresence package
// it never appeared under Settings › Focus › Add Filter › App Filters, though the metadata had it).


enum FocusStatusOption: String, AppEnum {
    case sleep, work

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Durum"
    static let caseDisplayRepresentations: [FocusStatusOption: DisplayRepresentation] = [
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
struct SeniFocusFilter: SetFocusFilterIntent {
    static let title: LocalizedStringResource = "seni durumu"
    static let description = IntentDescription("Bu odak açıkken seni'de görünen durumun.")

    @Parameter(title: "Durum")
    var status: FocusStatusOption?

    var displayRepresentation: DisplayRepresentation {
        switch status {
        case .sleep: "Uyuyor"
        case .work: "Çalışıyor"
        case nil: "Durum seç"
        }
    }

    init() {}

    @MainActor
    func perform() async throws -> some IntentResult {
        PresenceEngine.shared.focusChanged(status?.mode ?? .off)
        return .result()
    }
}
