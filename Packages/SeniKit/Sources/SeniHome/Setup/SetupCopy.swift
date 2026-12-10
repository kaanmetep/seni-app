#if os(iOS)
import SeniCloud
import SeniCore
import SwiftUI

/// Every sentence of the setup guide. Short, warm, says why before asking, and tells the user
/// what iOS is about to show so the system prompt is never a surprise.
struct SetupCopy {
    let snapshot: CornerSnapshot?

    /// "Ece": the partner, or before they join the name typed during onboarding.
    private var other: String? {
        if let partner = snapshot?.partner { return HomeCopy.first(partner.name) }
        let typed = DraftStore().load()?.otherName.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return typed.isEmpty ? nil : HomeCopy.first(typed)
    }
    private var they: String { other ?? String(localized: "O") }

    // MARK: Intro

    var introTitle: String {
        // what the setup is for: everything updating by itself (Kaan 2026-12-10: not "for Ece")
        return String(localized: "Telefonunu hazırlayalım.")
    }

    func introDetail(_ count: Int) -> String {
        count <= 1
            ? String(localized: "Tek bir izin, birkaç saniye. Sonra her şey kendiliğinden olur.")
            : String(localized: "Bir kerelik, yaklaşık bir dakika. Sonra her şey kendiliğinden olur.")
    }

    var promise: String {
        String(localized: "Tam konumun telefonundan çıkmaz. Hepsini istediğin an Ayarlar'dan kapatırsın.")
    }

    // MARK: Steps

    func title(_ step: SetupStep) -> String {
        switch step {
        case .notifications:
            return other.map { String(localized: "\($0) eve varınca haberin olsun.") }
                ?? String(localized: "Eve varınca haberin olsun.")
        case .home: return String(localized: "Şu an evde misin?")
        case .always: return String(localized: "Bir adım daha.")
        case .motion: return String(localized: "Yola çıkınca “Yolda”.")
        case .distance: return String(localized: "Aranızda kaç km.")
        case .steps: return String(localized: "Bugün kaç adım.")
        case .sleep: return String(localized: "Uyuyunca “Uyuyor”.")
        case .alarm: return String(localized: "Alarmın seni'de çalsın.")
        case .widget:
            // "Ece'yi" / "Kaan'ı": vowel harmony
            guard let other else { return String(localized: "Ana ekranına koy.") }
            return String(localized: "\(TurkishSuffix.accusative(other)) ana ekranına koy.")
        case .lockWidget: return String(localized: "Kilit ekranına da koy.")
        }
    }

    func detail(_ step: SetupStep) -> String {
        switch step {
        case .notifications:
            return String(localized: "Eve varınca ve bir ligde öne geçince. Başka hiçbir şey gelmez.")
        case .home:
            return String(localized: "Eve gelip gidişin kendiliğinden “Evde” ya da “Dışarıda” olur. \(they) sadece bunu görür, konumunu asla.")
        case .always:
            return String(localized: "Uygulama kapalıyken de eve vardığını anlayabilmemiz için. Pil harcamaz: iOS seni'yi sadece eve girip çıkarken bir anlığına uyandırır.")
        case .distance:
            return String(localized: "İkinizin arasındaki mesafe ana ekranda görünür. Konumun kabaca, yüz metreye yuvarlanıp gider; \(they) sadece km'yi görür.")
        case .steps:
            return String(localized: "Bugünkü adımlarınız yan yana görünür. Sadece sayı gider, başka hiçbir hareket verin.")
        case .motion:
            return String(localized: "Arabada, yürürken ya da bisiklette. Hareket verin telefonundan çıkmaz; sadece “Yolda” gider.")
        case .sleep:
            return String(localized: "Uyku odağın açılınca \(they) uyuduğunu görür. Bunu iOS Ayarlar'ında bir kez bağlıyorsun:")
        case .alarm:
            return String(localized: "Sessizde bile çalar. \(they) “alarmına 7 dk var”ı görür, kapattığında da uyandığını.")
        case .widget:
            return String(localized: "Telefonunu her açtığında görürsün. Widget'ı iOS'ta sen ekliyorsun; yirmi saniye sürer:")
        case .lockWidget:
            return String(localized: "Telefonu açmadan, saatin hemen altında görürsün. Bunu da iOS'ta sen ekliyorsun:")
        }
    }

    /// What iOS is about to show, so the prompt isn't a surprise.
    func hint(_ step: SetupStep) -> String? {
        switch step {
        case .notifications: String(localized: "Birazdan iOS soracak: “İzin Ver”.")
        case .home: String(localized: "iOS soracak: “Uygulamayı Kullanırken”. Tam Konum açık kalsın.")
        case .always: String(localized: "Çıkan pencerede “Her Zaman” yazan seçeneğe dokun.")
        case .motion: String(localized: "iOS soracak; onaylaman yeterli.")
        case .distance: String(localized: "İzin daha önce verilmediyse iOS soracak: “Uygulamayı Kullanırken”.")
        case .steps: String(localized: "İzin daha önce verilmediyse iOS soracak; onaylaman yeterli.")
        case .sleep, .widget, .lockWidget: nil
        case .alarm: String(localized: "iOS soracak: “İzin Ver”.")
        }
    }

    func primary(_ step: SetupStep) -> String {
        switch step {
        case .notifications: String(localized: "Bildirimleri aç")
        case .home: String(localized: "Evet, ev burası")
        case .always: String(localized: "Devam")
        case .motion: String(localized: "İzin ver")
        case .distance: String(localized: "Mesafeyi paylaş")
        case .steps: String(localized: "Adımlarımı paylaş")
        case .sleep: String(localized: "Bağladım, deneyelim")
        case .alarm: String(localized: "Alarmlara izin ver")
        case .widget: String(localized: "Ana ekrana gidiyorum")
        case .lockWidget: String(localized: "Kilit ekranına gidiyorum")
        }
    }

    func secondary(_ step: SetupStep) -> String {
        switch step {
        case .home: String(localized: "Evde değilim")
        case .sleep: String(localized: "Sonra yaparım")
        case .widget, .lockWidget: String(localized: "Sonra eklerim")
        case .always: String(localized: "Böyle kalsın")
        default: String(localized: "Şimdi değil")
        }
    }

    /// Settings path for the Sleep Focus filter, one line each.
    /// (iOS: Uyku's page is long; "Odak Filtreleri" is the last section, under everything.)
    let sleepPath: [String] = [
        String(localized: "Ayarlar › Odak › Uyku"),
        String(localized: "En alta kaydır › Filtre Ekle"),
        String(localized: "Uygulamalar'dan seni'yi seç"),
        String(localized: "Durum: “Uyuyor” › sağ üstte Ekle"),
    ]

    /// Shown under the sleep path: the Focus may not exist yet.
    let sleepNoFocus = String(localized: "Odak'ta Uyku yoksa sağ üstteki + ile ekle.")

    /// The lock screen, iOS 17+ wording.
    let lockPath: [String] = [
        String(localized: "Kilit ekranında boş bir yere basılı tut"),
        String(localized: "Özelleştir › Kilit Ekranı"),
        String(localized: "Saatin altındaki boş kutuya dokun"),
        String(localized: "Listeden seni'yi seç › Bitti"),
    ]

 /// The four moves, iOS 18+ wording ("Düzenle › Widget Ekle"); iOS 17 has a "+" instead.
    var widgetPath: [String] {
        var second = String(localized: "Sol üstte Düzenle › Widget Ekle")
        if #unavailable(iOS 18.0) { second = String(localized: "Sol üstteki + işaretine dokun") }
        return [String(localized: "Ana ekranda boş bir yere basılı tut"),
                second,
                String(localized: "Aramaya “seni” yaz, seni'ye dokun"),
                String(localized: "Kaydırıp bir grup seç › Widget Ekle"),
                String(localized: "İstersen basılı tut › Widget'ı Düzenle")]
    }

    let widgetWaiting = String(localized: "Ekleyip buraya dön; döndüğünde anlarız.")

    let focusTest = String(localized: "Şimdi Denetim Merkezi'ni aç, Uyku'yu bir an açıp kapat ve buraya dön.")
    let focusWaiting = String(localized: "Bekliyorum…")

    func doneLine(_ step: SetupStep) -> String {
        switch step {
        case .notifications: String(localized: "Bildirimler açık.")
        case .home: String(localized: "Evin kaydedildi.")
        case .always: String(localized: "Uygulama kapalıyken de çalışacak.")
        case .motion: String(localized: "“Yolda” hazır.")
        case .distance: String(localized: "Mesafe paylaşılıyor.")
        case .steps: String(localized: "Adımların paylaşılıyor.")
        case .sleep: String(localized: "Filtre çalışıyor. Uyku'yu kapatabilirsin.")
        case .alarm: String(localized: "Alarmlar hazır.")
        case .widget: String(localized: "Widget'ın yerinde.")
        case .lockWidget: String(localized: "Kilit ekranında da var.")
        }
    }

    // MARK: Problems

    func problemTitle(_ code: SetupIssue.Code) -> String {
        switch code {
        case .notificationsOff: String(localized: "Bildirimler kapalı.")
        case .pushNotRegistered: String(localized: "Bildirimler bu telefona ulaşamıyor.")
        case .locationServicesOff: String(localized: "Telefonunda konum tamamen kapalı.")
        case .locationDenied: String(localized: "Konum izni verilmedi.")
        case .onlyWhileUsing: String(localized: "Şimdilik sadece uygulama açıkken.")
        case .impreciseLocation: String(localized: "“Tam Konum” kapalı.")
        case .homeMissing: String(localized: "Konumun bulunamadı.")
        case .homeInaccurate: String(localized: "Evinin yeri tam oturmadı.")
        case .motionDenied: String(localized: "Hareket izni verilmedi.")
        case .fitnessTrackingOff: String(localized: "Fitness Takibi telefonda kapalı.")
        case .sleepFilterUnverified: String(localized: "Filtre bize ulaşmadı.")
        case .alarmDenied: String(localized: "Alarm izni verilmedi.")
        case .widgetMissing: String(localized: "Widget'ı göremedik.")
        case .lockWidgetMissing: String(localized: "Kilit ekranında göremedik.")
        case .lowPowerMode: String(localized: "Düşük Güç Modu açık.")
        case .backgroundRefreshOff: String(localized: "Arka planda yenileme kapalı.")
        case .offline: String(localized: "İnternet yok.")
        }
    }

    func problemBody(_ code: SetupIssue.Code, accuracy: Double? = nil) -> String {
        switch code {
        case .notificationsOff:
            return String(localized: "Ayarlar'da Bildirimler'i açınca buraya dön; gerisini biz anlarız.")
        case .pushNotRegistered:
            return String(localized: "Kendiliğinden tekrar deniyoruz. İnternetin açık mı?")
        case .locationServicesOff:
            return String(localized: "Ayarlar › Gizlilik ve Güvenlik › Konum Servisleri'ni aç, sonra buraya dön.")
        case .locationDenied:
            return String(localized: "Ayarlar'da Konum'a dokun, “Her Zaman”ı seç. Döndüğünde kaldığın yerden devam ederiz.")
        case .onlyWhileUsing:
            return String(localized: "Eve vardığın, uygulamayı açınca görünür. Kendiliğinden olsun istersen Ayarlar › Konum › “Her Zaman”.")
        case .impreciseLocation:
            return String(localized: "Kapalıyken iOS konumu kilometrelerce bulanıklaştırıyor; evini ayırt edemeyiz. Ayarlar › Konum › Tam Konum.")
        case .homeMissing:
            return String(localized: "İçeride GPS zorlanabiliyor. Bir pencereye yaklaşıp tekrar dene.")
        case .homeInaccurate:
            let meters = accuracy.map { Int($0.rounded()) }.map { String(localized: "±\($0) m ile kaydedildi. ") } ?? ""
            return meters + String(localized: "Pencere kenarında tekrar kaydedersen daha iyi oturur.")
        case .motionDenied:
            return String(localized: "Ayarlar'da Hareket ve Fitness'ı açınca buraya dön.")
        case .fitnessTrackingOff:
            return String(localized: "Ayarlar › Gizlilik ve Güvenlik › Hareket ve Fitness › Fitness Takibi'ni aç, sonra buraya dön.")
        case .sleepFilterUnverified:
            return String(localized: "Uyku odağının filtrelerinde seni var mı, “Uyuyor” seçili mi? Ekledikten sonra Uyku'yu bir an aç.")
        case .alarmDenied:
            return String(localized: "Ayarlar'da Alarmlar'ı açabilirsin.")
        case .widgetMissing:
            return String(localized: "Galeride “seni” çıkmadıysa telefonu bir kez kapatıp aç; iOS yeni uygulamaların widget'larını bazen geç gösteriyor.")
        case .lockWidgetMissing:
            return String(localized: "Saatin altındaki kutuya dokunup listeden seni'yi seçince sağ üstte Bitti'ye basman gerekiyor.")
        case .lowPowerMode:
            return String(localized: "Durumun biraz geç güncellenebilir. Kapatınca normale döner.")
        case .backgroundRefreshOff:
            return String(localized: "Durumun bazen ancak uygulamayı açınca güncellenir.")
        case .offline:
            return String(localized: "Bağlanınca her şey kendiliğinden gider.")
        }
    }

    // MARK: Summary

    func summaryTitle(blocking: Int) -> String {
        blocking == 0 ? String(localized: "Hazırsın.") : String(localized: "Neredeyse hazır.")
    }

    func summaryDetail(blocking: Int, review: Bool) -> String {
        if review { return String(localized: "Neyin açık olduğunu ve bir şey bozulduysa nasıl düzeleceğini burada görürsün.") }
        if blocking == 0 {
            return String(localized: "\(they) artık seni görecek.")
        }
        return String(localized: "Birkaç şey eksik. İstersen şimdi, istersen sonra Ayarlar'dan.")
    }

    let widgetItem = String(localized: "Ana ekran widget'ı")
    let lockItem = String(localized: "Kilit ekranı widget'ı")

    func itemTitle(_ share: LiveShare?) -> String {
        guard let share else { return String(localized: "Bildirimler") }
        switch share {
        case .place: return String(localized: "Evde / dışarıda")
        case .moving: return String(localized: "Yolda")
        case .sleep: return String(localized: "Uyuyor")
        case .battery: return String(localized: "Şarj")
        }
    }

    let distanceItem = String(localized: "Mesafe")
    let stepsItem = String(localized: "Adımlar")

    let stuck = String(localized: "Takıldın mı? Bize yaz; telefonunun durumunu biz ekleriz.")
    let contact = String(localized: "Bir sorun mu var? Bize yaz")
}
#endif
