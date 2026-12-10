import SeniCore
import SeniDesign
import SwiftUI

/// Every sentence that changes with the connection kind or the names lives here,
/// so the step views stay purely about layout.
struct OnboardingCopy {
    let draft: OnboardingDraft

    private var other: String { draft.otherName.trimmed }

    var heroTitle: LocalizedStringKey { "Sadece\nikinize ait." }

    /// The second screen: three small scenes that introduce the app, tailored to the kind.
    struct Intro {
        struct Card { let name: String; let icon: StatusIcon; let status: String; let meta: String }
        struct Note { let name: String; let text: String; let time: String }
        enum Number { case count(Int, suffix: String?), score(Int, Int) }

        // scene 1: scattered status cards
        let cards: [Card]
        let seeTitle: LocalizedStringKey
        let seeDetail: String
        // scene 2: stacked notification cards
        let notes: [Note]
        let touchTitle: LocalizedStringKey
        let touchDetail: String
        // scene 3: a big number
        let number: Number
        let countTitle: LocalizedStringKey
        let countDetail: String
    }

    var intro: Intro {
        Intro(
            cards: [
                .init(name: "Elif", icon: .home, status: String(localized: "Evde"), meta: String(localized: "25 dk")),
                .init(name: "Elif", icon: .onTheWay, status: String(localized: "Yolda"), meta: String(localized: "sana geliyor")),
                .init(name: "Elif", icon: .sleeping, status: String(localized: "Uyuyor"), meta: String(localized: "iyi geceler")),
            ],
            seeTitle: "Ne yaptığını gör",
            seeDetail: String(localized: "Evde mi, yolda mı, uyuyor mu. Hep ana ekranında."),
            notes: [
                .init(name: "Elif", text: String(localized: "seni özledi"), time: String(localized: "şimdi")),
                .init(name: "Elif", text: String(localized: "uyumaya gitti"), time: String(localized: "1 sa")),
            ],
            touchTitle: "Özlediğini hissettir",
            touchDetail: String(localized: "Tek dokunuş, yazmadan."),
            number: .count(412, suffix: String(localized: "gün")),
            countTitle: "Her günü sayın",
            countDetail: String(localized: "Aşk sayacı, kavuşmaya kalan gün.")
        )
    }

    var heroSubtitle: LocalizedStringKey { "Telefonunu her açtığında\no da orada." }

    var otherNameLabel: LocalizedStringKey { "O" }

    var otherNamePlaceholder: LocalizedStringKey { "Onun adı" }

    var sinceLabel: LocalizedStringKey { "Ne zamandan beri" }

    var sinceResult: LocalizedStringKey { "gündür\nbirliktesiniz." }

    /// Shown on the partner's tile before they join.
    var otherDisplayName: String { other.isEmpty ? "O" : other }

    var inviteTitle: String {
        guard !other.isEmpty else { return String(localized: "Onu\nçağır.") }
        return TurkishSuffix.accusative(other) + "\n" + String(localized: "çağır.")
    }

    var inviteSubtitle: LocalizedStringKey { "Bu anahtar yalnızca onun." }

    var saveSubtitle: String {
        let name = other.isEmpty ? String(localized: "onu") : TurkishSuffix.accusative(other)
        return String(localized: "Giriş yap, sonra \(name) çağır.")
    }

    func shareMessage(_ code: String) -> String {
        let key = InviteCode.display(code)
        return String(localized: "seni'de seni bekliyorum. Uygulamayı indir, \"Davet kodum var\"a dokun ve şu anahtarı yaz: \(key)")
    }

    func inviteURL(_ code: String) -> URL {
        URL(string: "https://getseni.app/j/\(code)")!
    }
}
