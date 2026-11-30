import SeniCore
import SeniDesign
import SwiftUI

/// Every sentence that changes with the connection kind or the names lives here,
/// so the step views stay purely about layout.
struct OnboardingCopy {
    let draft: OnboardingDraft

    private var kind: ConnectionKind { draft.kind }
    private var other: String { draft.otherName.trimmed }

    /// The answer to "Seni'yi kiminle kullanacaksın?"
    static func whoWord(_ kind: ConnectionKind) -> LocalizedStringKey {
        switch kind {
        case .love: "Sevgilimle."
        case .bff: "Arkadaşımla."
        case .crew: "Arkadaş grubumla."
        }
    }

    var heroTitle: LocalizedStringKey {
        switch kind {
        case .love: "Sadece\nikinize ait."
        case .bff: "Sadece\nikinize ait."
        case .crew: "Sadece\nsize ait."
        }
    }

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
        switch kind {
        case .love:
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
        case .bff:
            Intro(
                cards: [
                    .init(name: "Zeynep", icon: .coffee, status: String(localized: "Kahvede"), meta: String(localized: "10 dk")),
                    .init(name: "Zeynep", icon: .studying, status: String(localized: "Derste"), meta: String(localized: "bitmek üzere")),
                    .init(name: "Zeynep", icon: .onTheWay, status: String(localized: "Yolda"), meta: String(localized: "sana geliyor")),
                ],
                seeTitle: "Ne yaptığını gör",
                seeDetail: String(localized: "Derste mi, kahvede mi, yolda mı. Hep ana ekranında."),
                notes: [
                    .init(name: "Zeynep", text: String(localized: "seni dürttü"), time: String(localized: "şimdi")),
                    .init(name: "Zeynep", text: String(localized: "dersten çıktı"), time: String(localized: "5 dk")),
                ],
                touchTitle: "Dürt, cevap bekle",
                touchDetail: String(localized: "Tek dokunuş, mesaj yazmadan."),
                number: .score(7, 4),
                countTitle: "Skoru tutun",
                countDetail: String(localized: "Kim kaç kez geç kaldı, kim haklıydı.")
            )
        case .crew:
            Intro(
                cards: [
                    .init(name: "Ece", icon: .coffee, status: String(localized: "Kahvede"), meta: String(localized: "şimdi")),
                    .init(name: "Mert", icon: .onTheWay, status: String(localized: "Yolda"), meta: String(localized: "10 dk")),
                    .init(name: "Deniz", icon: .home, status: String(localized: "Evde"), meta: String(localized: "1 sa")),
                ],
                seeTitle: "Kim ne yapıyor, gör",
                seeDetail: String(localized: "Hepiniz tek widget'ta, ana ekranında."),
                notes: [
                    .init(name: "Mert", text: String(localized: "neredesiniz?"), time: String(localized: "şimdi")),
                    .init(name: "Ece", text: String(localized: "geliyorum, 5 dk"), time: String(localized: "şimdi")),
                ],
                touchTitle: "Herkesi tek dokunuşla çağır",
                touchDetail: String(localized: "Grup sohbetinde kaybolmadan."),
                number: .count(12, suffix: String(localized: "gün")),
                countTitle: "Buluşmaya kaç gün kaldı",
                countDetail: String(localized: "Tatil, doğum günü, maç gecesi.")
            )
        }
    }

    var heroSubtitle: LocalizedStringKey {
        kind == .crew ? "Telefonunu her açtığında\nonlar da orada." : "Telefonunu her açtığında\no da orada."
    }

    var otherNameLabel: LocalizedStringKey {
        switch kind {
        case .love: "O"
        case .bff: "Arkadaşın"
        case .crew: "Grubun adı"
        }
    }

    var otherNamePlaceholder: LocalizedStringKey {
        switch kind {
        case .love: "Onun adı"
        case .bff: "Arkadaşının adı"
        case .crew: "Kızlar"
        }
    }

    var sinceLabel: LocalizedStringKey {
        switch kind {
        case .love: "Ne zamandan beri"
        case .bff: "Ne zamandan beri arkadaşsınız"
        case .crew: "Ne zamandan beri tanışıyorsunuz"
        }
    }

    var sinceResult: LocalizedStringKey {
        switch kind {
        case .bff: "gündür\narkadaşsınız."
        case .crew: "gündür\nbir aradasınız."
        case .love: "gündür\nbirliktesiniz."
        }
    }

    /// Shown on the partner's tile before they join.
    var otherDisplayName: String {
        other.isEmpty ? (kind == .crew ? "Grup" : "O") : other
    }

    var inviteTitle: String {
        if kind == .crew { return String(localized: "Grubunu\nçağır.") }
        guard !other.isEmpty else { return String(localized: "Onu\nçağır.") }
        return TurkishSuffix.accusative(other) + "\n" + String(localized: "çağır.")
    }

    var inviteSubtitle: LocalizedStringKey {
        kind == .crew ? "Bu anahtarla beş kişi daha katılabilir." : "Bu anahtar yalnızca onun."
    }

    var saveSubtitle: String {
        if kind == .crew { return String(localized: "Seçimlerin hazır. Kaydet, sonra grubunu çağır.") }
        let name = other.isEmpty ? String(localized: "onu") : TurkishSuffix.accusative(other)
        return String(localized: "Seçimlerin hazır. Kaydet, sonra \(name) çağır.")
    }

    func shareMessage(_ code: String) -> String {
        let key = InviteCode.display(code)
        if kind == .crew {
            let group = other.isEmpty ? String(localized: "Grubumuz") : other
            return String(localized: "seni'de \(group) seni bekliyor. Uygulamayı indir, \"Davet kodum var\"a dokun ve şu anahtarı yaz: \(key)")
        }
        return String(localized: "seni'de seni bekliyorum. Uygulamayı indir, \"Davet kodum var\"a dokun ve şu anahtarı yaz: \(key)")
    }

    func inviteURL(_ code: String) -> URL {
        URL(string: "https://getseni.app/j/\(code)")!
    }
}
