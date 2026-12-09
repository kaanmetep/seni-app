#if os(iOS)
import SeniCloud
import SeniCore
import SeniDesign
import SeniPresence
import SeniStore
import StoreKit
import SwiftUI

/// Settings: a profile tile on top, then grouped tiles of rows (a small line glyph, the title,
/// the value on the right). Everything edits in place or in a small sheet; nothing leaves the app
/// except the legal links and the App Store's own subscription sheet.
struct SettingsView: View {
    @Bindable var model: CornerModel
    @State private var subs = Subscriptions.shared
    @State private var presence = PresenceEngine.shared
    @AppStorage(SharedSettings.shareDistanceKey) private var shareDistance = false
    @AppStorage(SharedSettings.shareStepsKey) private var shareSteps = false
    @State private var shareBattery = LiveShare.sharesBattery()
    @AppStorage("seni.wakeAlarm") private var wakeAlarm: Double = 0   // seconds since midnight, 0 = off

    @State private var sheet: SettingsSheet?
    @State private var managingSubscription = false
    @State private var confirmLeave = false
    @State private var confirmDelete = false
    @State private var confirmSignOut = false
    @State private var confirmDevReset = false
    @State private var focusHelp = false
    @State private var setupReview: SetupRequest?
    @State private var writing = false
    @State private var restored = 0
    @Environment(\.dismiss) private var dismiss
    @Environment(\.neonTint) private var tint

    private var snap: CornerSnapshot? { model.snapshot }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                // Each section is boxed in AnyView on purpose: built inline, the whole page is one huge
                // value on the stack, and in Debug builds that overflowed the phone's 1 MB main-thread
                // stack (crash on opening Settings; the Mac simulator has 8 MB and never showed it).
                AnyView(SheetHeader(title: "Ayarlar"))
                AnyView(profile.padding(.top, 20))
                AnyView(pairSection)
                AnyView(autoSection)
                AnyView(shareSection)
                AnyView(subscriptionSection)
                AnyView(supportSection)
                AnyView(accountSection)
                AnyView(devSection)
                AnyView(versionFooter)
            }
            .padding(.horizontal, 20)
        }
        .sheetTopFade()
        .seniSheet([.large])
        .sensoryFeedback(.success, trigger: restored)
        .manageSubscriptionsSheet(isPresented: $managingSubscription)
        .fullScreenCover(item: $setupReview) { request in
            SetupGuide(request: request, snapshot: snap, pushRegistered: { model.pushRegistered }) { setupReview = nil }
                .environment(\.neonTint, model.kind.tint)
                .environment(\.locale, Locale(identifier: "tr_TR"))
        }
        .sheet(isPresented: $writing) {
            SupportSheet(topic: "settings") {
                // what the guide would see, gathered synchronously from the last known state
                SetupModel.lastDiagnostics ?? [:]
            }
            .environment(\.neonTint, model.kind.tint)
            .task { await SetupModel.prepareDiagnostics(pushRegistered: model.pushRegistered) }
        }
        .onAppear { presence.start() }
        // the toggles act now, not at the next launch
        .onChange(of: shareDistance) { _, on in
            Task { if on { await model.startSharingDistance() } else { await model.stopSharingDistance() } }
        }
        .onChange(of: shareBattery) { _, on in LiveShare.setSharesBattery(on) }
        .onChange(of: shareSteps) { _, on in
            if on { Task { await model.startSharingSteps() } }
        }
        .sheet(item: $sheet) { which in
            sheetView(which)
                .environment(\.neonTint, tint)
                .environment(\.locale, Locale(identifier: "tr_TR"))
        }
        .alert("Uyku ve iş odağı", isPresented: $focusHelp) {
            Button("Tamam", role: .cancel) {}
        } message: {
            Text("Ayarlar › Odak › Uyku (veya İş) › Odak Filtreleri › Filtre Ekle › seni. Odak açılınca \"Uyuyor\" ya da \"Çalışıyor\" olursun, kapanınca kendiliğinden düzelir.")
        }
        .confirmationDialog(leaveTitle, isPresented: $confirmLeave, titleVisibility: .visible) {
            Button(leaveTitle, role: .destructive) { Task { if await model.leave() { dismiss() } } }
        } message: {
            Text(verbatim: leaveMessage)
        }
        .confirmationDialog("Çıkış yapılsın mı?", isPresented: $confirmSignOut, titleVisibility: .visible) {
            Button("Çıkış yap", role: .destructive) { Task { await model.signOut(); dismiss() } }
        }
        #if DEBUG
        .confirmationDialog("Her şey silinsin mi?", isPresented: $confirmDevReset, titleVisibility: .visible) {
            Button("Hesabı sil ve baştan başla", role: .destructive) {
                Task { if await model.devResetEverything() { dismiss() } }
            }
        } message: {
            Text("Hesap, bağlantı ve sayaçlar sunucudan silinir; telefondaki her şey unutulur ve ilk ekrana dönersin.")
        }
        #endif
        .confirmationDialog("Hesabın silinsin mi?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Hesabımı kalıcı olarak sil", role: .destructive) { Task { if await model.deleteAccount() { dismiss() } } }
        } message: {
            Text("Adın, durumun, konum bilgin ve sayaçlardaki payın kalıcı olarak silinir. Bu geri alınamaz. Aboneliğin varsa App Store'dan ayrıca iptal etmen gerekir.")
        }
    }

    @ViewBuilder private var pairSection: some View {
            group("İkiniz") {
                row("calendar", "Ne zamandan beri", value: snap.map { $0.since.formatted(.dateTime.day().month(.abbreviated).year()) }) {
                    sheet = .since
                }
                divider
                row("hourglass", String(localized: "Kavuşma günü"),
                    value: snap?.reunion.map { $0.formatted(.dateTime.day().month(.abbreviated)) } ?? String(localized: "Yok")) {
                    sheet = .reunion
                }
                divider
                row("square.grid.2x2", "Sayaçlar", value: snap.map { "\($0.trackers.count)" }) { sheet = .trackers }
                if let snap, !snap.isFull {
                    divider
                    ShareLink(item: HomeCopy.inviteURL(snap), message: Text(verbatim: HomeCopy.shareMessage(snap)),
                  preview: ShareInvite.preview(code: InviteCode.display(snap.inviteCode))) {
                        rowLabel("person.badge.plus", Text("Davet anahtarı"),
                                 value: InviteCode.display(snap.inviteCode), chevron: "arrow.up.right")
                    }
                    .buttonStyle(TilePressStyle())
                }
            }
    }

    @ViewBuilder private var autoSection: some View {
            group("Otomatik durum", footer: "Tam konumun telefonundan çıkmaz; sadece evde mi dışarıda mı olduğun paylaşılır.") {
                row("checklist", "Kurulum ve izinler", value: nil) { setupReview = .review }
                divider
                row("house", "Ev konumu", value: presence.home == nil ? String(localized: "Ayarla") : String(localized: "Ayarlı")) {
                    Task { await presence.setHomeHere() }
                }
                if presence.home != nil {
                    divider
                    row("xmark.circle", "Ev konumunu sil", value: nil, chevron: nil) { presence.clearHome() }
                }
                divider
                row("figure.walk", "Hareket (yolda)", value: motionValue) { presence.enableMotion() }
                divider
                row("moon", "Uyku ve iş odağı", value: String(localized: "Nasıl?")) { focusHelp = true }
                if #available(iOS 26.0, *) {
                    divider
                    row("alarm", "Uyandırma alarmı", value: alarmValue) { sheet = .alarm }
                }
            }
            if let error = presence.lastError {
                Text(verbatim: error)
                    .font(.system(size: 12.5))
                    .foregroundStyle(Palette.ink.opacity(0.8))
                    .padding(.horizontal, 6)
                    .padding(.top, 8)
            }
    }

    @ViewBuilder private var shareSection: some View {
            group("Paylaşım") {
                toggleRow("location", "Mesafe", isOn: $shareDistance,
                          note: "Karşı taraf sadece aranızdaki km'yi görür, konumunu asla.")
                divider
                toggleRow("shoeprints.fill", "Adımlar", isOn: $shareSteps, note: "Bugünkü adım sayın ana ekranda görünür.")
                divider
                toggleRow("battery.75percent", "Şarj", isOn: $shareBattery, note: "Şarjın azaldığında karşı taraf görür.")
            }
    }

    @ViewBuilder private var subscriptionSection: some View {
            group("Abonelik") {
                rowLabel("sparkle", "Durum", value: subscriptionValue, chevron: nil)
                divider
                row("creditcard", "Aboneliği yönet", value: nil) { managingSubscription = true }
                divider
                row("arrow.clockwise", "Satın alımları geri yükle", value: restored > 0 ? String(localized: "Tamam") : nil, chevron: nil) {
                    Task { await subs.restore(); restored += 1 }
                }
            }
    }

    @ViewBuilder private var supportSection: some View {
            group("Destek") {
                linkRow("hand.raised", "Gizlilik Politikası", url: URL(string: "https://getseni.app/privacy")!)
                divider
                linkRow("doc.text", "Kullanım Koşulları", url: URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!)
                divider
                row("envelope", "Bize yaz", value: nil) { writing = true }
            }
    }

    @ViewBuilder private var accountSection: some View {
            group("Hesap") {
                row("person.crop.circle.badge.minus", leaveTitle, value: nil, chevron: nil) { confirmLeave = true }
                divider
                row("rectangle.portrait.and.arrow.right", "Çıkış yap", value: nil, chevron: nil) { confirmSignOut = true }
                divider
                row("trash", "Hesabımı sil", value: nil, chevron: nil, isDestructive: true) { confirmDelete = true }
            }
    }

    @ViewBuilder private var devSection: some View {
        #if DEBUG
            group("Geliştirici", footer: "Sadece geliştirme sürümünde görünür. Önizlemeler sunucuya bir şey yazmaz; üstteki şeritten gerçeğe dönersin. iOS izinleri (konum, bildirim, hareket) silinmez; onları da sıfırlamak için uygulamayı silip yeniden kur.") {
                row("person.badge.plus", "Partner davetle katıldı", value: nil, chevron: nil) {
                    dismiss()
                    Task { await model.devSimulateJoin() }
                }
                divider
                row("arrow.left.arrow.right", "Partnerin gözünden gör", value: nil, chevron: nil) {
                    dismiss()
                    model.devViewAsPartner()
                }
                divider
                row("arrow.counterclockwise", "Her şeyi sil, baştan başla", value: nil, chevron: nil, isDestructive: true) {
                    confirmDevReset = true
                }
            }
        #endif
    }

    @ViewBuilder private var versionFooter: some View {
            HStack(spacing: 8) {
                Wordmark(size: 15)
                Text(verbatim: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")
                    .font(Typography.mono)
                    .foregroundStyle(Palette.faint)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 34)
            .padding(.bottom, 30)
    }

    // MARK: Profile

    /// Me, big: a monogram in the tint's light, my name, who I'm with. Tap to rename.
    private var profile: some View {
        Button { sheet = .myName } label: {
            HStack(spacing: 14) {
                Text(verbatim: String((snap?.myself?.name ?? "?").prefix(1)).uppercased(with: Locale(identifier: "tr_TR")))
                    .font(Typography.serif(24))
                    .foregroundStyle(Palette.ink)
                    .frame(width: 56, height: 56)
                    .background(Circle().fill(Palette.chip))
                    .overlay(Circle().strokeBorder(tint.glow.color.opacity(0.35), lineWidth: 1))
                    .shadow(color: tint.glow.color.opacity(0.35), radius: 12)
                VStack(alignment: .leading, spacing: 3) {
                    Text(verbatim: snap?.myself?.name ?? "")
                        .font(Typography.serif(22))
                        .tracking(-0.4)
                        .foregroundStyle(Palette.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Text(verbatim: withLine)
                        .font(.system(size: 13))
                        .foregroundStyle(Palette.mute)
                        .lineLimit(1)
                }
                Spacer(minLength: 8)
                TileChip("Adını değiştir")
            }
            .tile(padding: 16, glow: 0.6, glowAt: .leading)
            .fixedSize(horizontal: false, vertical: true)
        }
        .buttonStyle(TilePressStyle())
    }

    private var withLine: String {
        guard let snap else { return "" }
        let days = String(localized: "\(snap.daysTogether) gün")
        guard let other = snap.partner?.name else { return String(localized: "Davet bekleniyor") }
        return "\(TurkishSuffix.comitative(other)) · \(days)"
    }

    // MARK: Sheets

    @ViewBuilder
    private func sheetView(_ which: SettingsSheet) -> some View {
        switch which {
        case .myName:
            TextEditSheet(title: "Adın", text: snap?.myself?.name ?? "", placeholder: "Adın") { name in
                Task { await model.setMyName(name) }
            }
        case .since:
            DatePickSheet(title: "Ne zamandan beri", mode: .past, date: snap?.since ?? Date(),
                          range: Date(timeIntervalSince1970: 0)...Date()) { date in
                Task { await model.setSince(date) }
            }
        case .reunion:
            DatePickSheet(title: "Kavuşma günü", mode: .future,
                          date: snap?.reunion ?? Date().addingTimeInterval(14 * 86400),
                          range: Calendar.current.startOfDay(for: Date())...Date().addingTimeInterval(5 * 365 * 86400),
                          onClear: snap?.reunion == nil ? nil : { Task { await model.setReunion(nil) } }) { date in
                Task { await model.setReunion(date) }
            }
        case .trackers:
            if let snap { TrackerEditor(snapshot: snap) { list in Task { await model.setTrackers(list) } } }
        case .alarm:
            AlarmSheet(seconds: wakeAlarm, tint: model.kind.tint.bloom.color, who: alarmWho) { seconds in wakeAlarm = seconds }
        }
    }

    // MARK: Copy

    private var leaveTitle: String {
        String(localized: "Bağlantıyı bitir")
    }

    private var leaveMessage: String {
        let other = snap?.partner.map { TurkishSuffix.comitative($0.name) } ?? String(localized: "Onunla")
        return String(localized: "\(other) bağlantın kapanır. Sayaçlardaki payın silinir. Aynı anahtarla yeniden bağlanabilirsin.")
    }

    private var alarmWho: String {
        return snap?.partner?.name ?? String(localized: "o")
    }

    private var alarmValue: String {
        guard wakeAlarm > 0 else { return String(localized: "Kapalı") }
        let h = Int(wakeAlarm) / 3600, m = (Int(wakeAlarm) % 3600) / 60
        return String(format: "%02d:%02d", h, m)
    }

    private var motionValue: String {
        switch presence.motionAccess {
        case .allowed: String(localized: "Açık")
        case .denied: String(localized: "Ayarlar'dan aç")
        default: String(localized: "Kapalı")
        }
    }

    private var subscriptionValue: String {
        if let until = subs.activeUntil, subs.isSubscribed {
            let plan = subs.activePlan == .yearly ? String(localized: "Yıllık") : String(localized: "Aylık")
            return String(localized: "\(plan) · \(until.formatted(.dateTime.day().month(.abbreviated)))")
        }
        if let s = snap, s.isPremium(), let until = s.premiumUntil {
            return String(localized: "Açık · \(until.formatted(.dateTime.day().month(.abbreviated))) bitiş")
        }
        return String(localized: "Yok")
    }

    // MARK: Rows

    private func group<Content: View>(_ title: LocalizedStringKey, footer: LocalizedStringKey? = nil,
                                      @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            TileCaption(title).padding(.leading, 6)
            VStack(spacing: 0) { content() }
                .padding(.vertical, 4)
                .background(TileSurface(radius: 22))
            if let footer {
                Text(footer)
                    .font(.system(size: 12))
                    .foregroundStyle(Palette.mute)
                    .padding(.horizontal, 6)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.top, 26)
    }

    private var divider: some View {
        Rectangle().fill(Palette.hairline.opacity(0.7)).frame(height: 1).padding(.leading, 58)
    }

    private func glyph(_ systemName: String, isDestructive: Bool = false) -> some View {
        Image(systemName: systemName)
            .font(.system(size: 14, weight: .regular))
            .foregroundStyle(isDestructive ? tint.mark.color : Palette.ink.opacity(0.85))
            .frame(width: 30, height: 30)
            .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Palette.chip))
    }

    private func rowLabel(_ symbol: String, _ title: Text, value: String?, chevron: String? = "chevron.right",
                          isDestructive: Bool = false) -> some View {
        HStack(spacing: 14) {
            glyph(symbol, isDestructive: isDestructive)
            title
                .font(.system(size: 16))
                .foregroundStyle(isDestructive ? tint.mark.color : Palette.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
            Spacer(minLength: 10)
            if let value {
                Text(verbatim: value)
                    .font(.system(size: 14))
                    .foregroundStyle(Palette.mute)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            if let chevron {
                Image(systemName: chevron)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(Palette.faint)
            }
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 54)
        .contentShape(Rectangle())
    }

    private func row(_ symbol: String, _ title: LocalizedStringKey, value: String?, chevron: String? = "chevron.right",
                     isDestructive: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            rowLabel(symbol, Text(title), value: value, chevron: chevron, isDestructive: isDestructive)
        }
        .buttonStyle(TilePressStyle())
    }

    @_disfavoredOverload
    private func row(_ symbol: String, _ title: String, value: String?, chevron: String? = "chevron.right",
                     isDestructive: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            rowLabel(symbol, Text(verbatim: title), value: value, chevron: chevron, isDestructive: isDestructive)
        }
        .buttonStyle(TilePressStyle())
    }

    private func rowLabel(_ symbol: String, _ title: LocalizedStringKey, value: String?, chevron: String? = "chevron.right") -> some View {
        rowLabel(symbol, Text(title), value: value, chevron: chevron)
    }

    private func toggleRow(_ symbol: String, _ title: LocalizedStringKey, isOn: Binding<Bool>, note: LocalizedStringKey) -> some View {
        HStack(alignment: .top, spacing: 14) {
            glyph(symbol)
            VStack(alignment: .leading, spacing: 3) {
                Toggle(isOn: isOn) {
                    Text(title).font(.system(size: 16)).foregroundStyle(Palette.ink)
                }
                .tint(tint.bloom.color)
                Text(note)
                    .font(.system(size: 12))
                    .foregroundStyle(Palette.mute)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.trailing, 50)
            }
            .padding(.top, 4)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
    }

    private func linkRow(_ symbol: String, _ title: LocalizedStringKey, url: URL) -> some View {
        Link(destination: url) { rowLabel(symbol, title, value: nil, chevron: "arrow.up.right") }
            .buttonStyle(TilePressStyle())
    }
}

private enum SettingsSheet: String, Identifiable {
    case myName, since, reunion, trackers, alarm
    var id: String { rawValue }
}

/// Rename: one big serif field on a tile, Kaydet below.
struct TextEditSheet: View {
    let title: LocalizedStringKey
    @State var text: String
    let placeholder: LocalizedStringKey
    let onSave: (String) -> Void
    @FocusState private var focused: Bool
    @Environment(\.dismiss) private var dismiss

    init(title: LocalizedStringKey, text: String, placeholder: LocalizedStringKey, onSave: @escaping (String) -> Void) {
        self.title = title
        _text = State(initialValue: text)
        self.placeholder = placeholder
        self.onSave = onSave
    }

    private var trimmed: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SheetHeader(title: title)
            TextField(text: $text) { Text(placeholder).foregroundStyle(Palette.faint) }
                .font(Typography.serif(28))
                .foregroundStyle(Palette.ink)
                .tint(Palette.ink)
                .focused($focused)
                .submitLabel(.done)
                .onSubmit(save)
                .onChange(of: text) { _, new in if new.count > 40 { text = String(new.prefix(40)) } }
                .tile(padding: 18, glow: 0.45, glowAt: .leading, radius: 22)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 20)
            Spacer(minLength: 16)
            Button(action: save) {
                Text("Kaydet")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(Palette.background)
                    .frame(maxWidth: .infinity)
                    .frame(height: 54)
                    .background(Capsule().fill(Palette.ink))
            }
            .buttonStyle(TilePressStyle())
            .disabled(trimmed.isEmpty)
            .opacity(trimmed.isEmpty ? 0.4 : 1)
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 12)
        .seniSheet([.height(300)])
        .onAppear { focused = true }
    }

    private func save() {
        guard !trimmed.isEmpty else { return }
        onSave(trimmed)
        dismiss()
    }
}

/// The wake-up alarm, set inside seni (AlarmKit): rings like the Clock app and lets the others see
/// "alarmına 7 dk var". Every day at the chosen time.
private struct AlarmSheet: View {
    let seconds: Double
    let tint: Color
    let who: String
    let onChange: (Double) -> Void
    @State private var time: Date
    @State private var error: String?
    @Environment(\.dismiss) private var dismiss

    init(seconds: Double, tint: Color, who: String, onChange: @escaping (Double) -> Void) {
        self.seconds = seconds
        self.tint = tint
        self.who = who
        self.onChange = onChange
        let start = Calendar.current.startOfDay(for: Date())
        _time = State(initialValue: seconds > 0 ? start.addingTimeInterval(seconds) : start.addingTimeInterval(8 * 3600))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SheetHeader(title: "Uyandırma alarmı")
            VStack(alignment: .leading, spacing: 0) {
                DatePicker("", selection: $time, displayedComponents: .hourAndMinute)
                    .datePickerStyle(.wheel)
                    .labelsHidden()
                    .frame(maxWidth: .infinity)
                    .frame(height: 170)
                    .clipped()
                    .environment(\.locale, Locale(identifier: "tr_TR"))
                Text(verbatim: error ?? String(localized: "Her gün çalar. Uyurken \(who) \"alarmına 7 dk var\" görür."))
                    .font(.system(size: 12.5))
                    .foregroundStyle(Palette.mute)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .tile(padding: 18, glow: 0.4, glowAt: .topLeading)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 20)
            Spacer(minLength: 16)
            Button { Task { await apply(time) } } label: {
                Text("Kur")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(Palette.background)
                    .frame(maxWidth: .infinity)
                    .frame(height: 54)
                    .background(Capsule().fill(Palette.ink))
            }
            .buttonStyle(TilePressStyle())
            if seconds > 0 {
                Button { Task { await apply(nil) } } label: {
                    Text("Alarmı kapat")
                        .font(.system(size: 14.5))
                        .foregroundStyle(Palette.mute)
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                }
                .buttonStyle(TilePressStyle())
                .padding(.top, 4)
            }
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 12)
        .seniSheet([.height(seconds > 0 ? 540 : 494)])
    }

    private func apply(_ date: Date?) async {
        guard #available(iOS 26.0, *) else { return }
        let service = WakeAlarmService.shared
        service.cancelAll()
        guard let date else {
            onChange(0)
            dismiss()
            return
        }
        guard await service.requestAuthorization() else {
            error = String(localized: "Alarm izni verilmedi. Ayarlar'dan açabilirsin.")
            return
        }
        let c = Calendar.current.dateComponents([.hour, .minute], from: date)
        do {
            _ = try await service.schedule(hour: c.hour ?? 8, minute: c.minute ?? 0, tint: tint)
            onChange(Double((c.hour ?? 8) * 3600 + (c.minute ?? 0) * 60))
            dismiss()
        } catch {
            self.error = String(localized: "Alarm kurulamadı. Tekrar dener misin?")
        }
    }
}

/// Keys shared between the app (uploads) and settings (toggles).
public enum SharedSettings {
    public static let shareDistanceKey = "seni.shareDistance"
    public static let shareStepsKey = "seni.shareSteps"
}

/// Choose the trackers again: the same drawings as onboarding, as tiles.
struct TrackerEditor: View {
    let snapshot: CornerSnapshot
    let onSave: ([Tracker]) -> Void
    @State private var selected: [Tracker]
    @State private var custom: [Tracker]
    @State private var adding = false
    @State private var newTitle = ""
    @Environment(\.dismiss) private var dismiss

    private let columns = [GridItem(.flexible(), spacing: Tile.gap), GridItem(.flexible(), spacing: Tile.gap)]

    init(snapshot: CornerSnapshot, onSave: @escaping ([Tracker]) -> Void) {
        self.snapshot = snapshot
        self.onSave = onSave
        let current = snapshot.trackers.map(\.tracker)
        _selected = State(initialValue: current)
        _custom = State(initialValue: current.filter(\.isCustom))
    }

    private var options: [Tracker] { TrackerCatalog.suggestions(for: snapshot.kind) + custom }

    var body: some View {
        ZStack(alignment: .bottom) {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    SheetHeader(title: "Neyi sayalım?", subtitle: "Seçtiklerin ana ekranda kutu olarak durur.")
                    LazyVGrid(columns: columns, spacing: Tile.gap) {
                        ForEach(options) { t in option(t) }
                        Button { adding = true } label: {
                            VStack(spacing: 10) {
                                TrackerArt(.pen, isLit: false).frame(height: 44).opacity(0.55)
                                Text("Kendin yaz").font(Typography.serif(16)).foregroundStyle(Palette.mute)
                                    .lineLimit(2, reservesSpace: true)
                            }
                            .frame(maxWidth: .infinity)
                            .frame(height: 112)
                            .background(RoundedRectangle(cornerRadius: 22, style: .continuous)
                                .strokeBorder(Palette.ink.opacity(0.12), style: StrokeStyle(lineWidth: 1, dash: [3, 4])))
                            .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                        }
                        .buttonStyle(TilePressStyle())
                    }
                    .padding(.top, 22)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 110)
            }
            .sheetTopFade()
            Button {
                // keep catalog order, then custom ones
                let ids = Set(selected.map(\.id))
                onSave(options.filter { ids.contains($0.id) })
                dismiss()
            } label: {
                Text(selected.isEmpty ? "Sayaçsız devam et" : "Kaydet · \(selected.count)")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(Palette.background)
                    .frame(maxWidth: .infinity)
                    .frame(height: 54)
                    .background(Capsule().fill(Palette.ink))
            }
            .buttonStyle(TilePressStyle())
            .padding(.horizontal, 20)
            .padding(.bottom, 12)
            .background(alignment: .bottom) {
                LinearGradient(colors: [Palette.background.opacity(0), Palette.background], startPoint: .top, endPoint: .center)
                    .frame(height: 120)
                    .allowsHitTesting(false)
            }
        }
        .seniSheet([.large])
        .sensoryFeedback(.selection, trigger: selected.count)
        .alert("Ne sayalım?", isPresented: $adding) {
            TextField("Örn. Kim bulaşığı yıkadı", text: $newTitle)
            Button("Ekle") {
                let title = newTitle.trimmingCharacters(in: .whitespacesAndNewlines)
                if !title.isEmpty {
                    let t = Tracker.custom(title: String(title.prefix(60)))
                    custom.append(t)
                    selected.append(t)
                }
                newTitle = ""
            }
            Button("Vazgeç", role: .cancel) { newTitle = "" }
        } message: {
            Text("Kim önde sayacı olur: dokun +1, basılı tut −1.")
        }
    }

    private func option(_ t: Tracker) -> some View {
        let isOn = selected.contains { $0.id == t.id }
        return Button {
            withAnimation(Motion.ease(0.4)) {
                if isOn { selected.removeAll { $0.id == t.id } } else { selected.append(t) }
            }
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top) {
                    TrackerArt(for: t, isLit: isOn).frame(width: 64, height: 40, alignment: .leading)
                    Spacer(minLength: 0)
                    SelectionDot(isOn: isOn)
                }
                Spacer(minLength: 6)
                Text(verbatim: t.title)
                    .font(Typography.serif(15.5))
                    .foregroundStyle(Palette.ink)
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .opacity(isOn ? 1 : 0.55)
            .tile(padding: 14, glow: isOn ? 0.8 : 0, glowAt: .topLeading, radius: 22)
            .frame(height: 112)
        }
        .buttonStyle(TilePressStyle())
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}
#endif
