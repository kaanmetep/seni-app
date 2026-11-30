#if os(iOS)
import SeniCloud
import SeniCore
import SeniDesign
import SeniPresence
import SeniStore
import StoreKit
import SwiftUI

/// Settings, as one calm typographic page: sections are captions, rows are serif lines with
/// hairlines, values sit on the right in mute. No grouped-list chrome.
struct SettingsView: View {
    @Bindable var model: CornerModel
    @State private var subs = Subscriptions.shared
    @State private var presence = PresenceEngine.shared
    @AppStorage(SharedSettings.shareDistanceKey) private var shareDistance = false
    @AppStorage(SharedSettings.shareStepsKey) private var shareSteps = false

    @State private var editingName = false
    @State private var nameDraft = ""
    @State private var editingGroupName = false
    @State private var pickingSince = false
    @State private var editingTrackers = false
    @State private var managingSubscription = false
    @State private var confirmLeave = false
    @State private var confirmDelete = false
    @State private var confirmSignOut = false
    @State private var focusHelp = false
    @State private var iconDone = false
    @State private var pickingAlarm = false
    @AppStorage("seni.wakeAlarm") private var wakeAlarm: Double = 0   // seconds since midnight, 0 = off
    @Environment(\.dismiss) private var dismiss

    private var snap: CornerSnapshot? { model.snapshot }

    var body: some View {
        ZStack {
            Palette.background.ignoresSafeArea()
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    HStack {
                        Text("Ayarlar").displayStyle(40)
                        Spacer()
                        Button { dismiss() } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 15, weight: .light))
                                .foregroundStyle(Palette.mute)
                                .frame(width: 44, height: 44, alignment: .trailing)
                        }
                        .accessibilityLabel(Text("Kapat"))
                    }
                    .padding(.top, 24)

                    section("Köşe")
                    row("Adın", value: snap?.myself?.name) { nameDraft = snap?.myself?.name ?? ""; editingName = true }
                    if snap?.kind == .crew {
                        row("Grubun adı", value: snap?.name) { nameDraft = snap?.name ?? ""; editingGroupName = true }
                    }
                    row(sinceTitle, value: snap.map { $0.since.formatted(.dateTime.day().month(.wide).year()) }) { pickingSince = true }
                    row("Sayaçlar", value: snap.map { "\($0.trackers.count)" }) { editingTrackers = true }
                    if let snap {
                        ShareLink(item: HomeCopy.inviteURL(snap), message: Text(verbatim: HomeCopy.shareMessage(snap))) {
                            rowLabel("Davet anahtarı", value: InviteCode.display(snap.inviteCode))
                        }
                        .buttonStyle(PressStyle())
                    }

                    section("Otomatik durum")
                    row("Ev konumu", value: presence.home == nil ? String(localized: "Ayarlanmadı") : String(localized: "Ayarlı")) {
                        Task { await presence.setHomeHere() }
                    }
                    if presence.home != nil {
                        quietAction("Ev konumunu sil") { presence.clearHome() }
                    }
                    row("Hareket (yolda)", value: motionValue) { presence.enableMotion() }
                    row("Uyku ve iş odağı", value: String(localized: "Nasıl?")) { focusHelp = true }
                    if #available(iOS 26.0, *) {
                        row("Uyandırma alarmı", value: alarmValue) { pickingAlarm = true }
                    }
                    toggleRow("Mesafeyi paylaş", isOn: $shareDistance,
                              note: "Karşı taraf sadece aranızdaki km'yi görür, konumunu asla.")
                    toggleRow("Adımlarını paylaş", isOn: $shareSteps, note: "Bugünkü adım sayın sayaçta görünür.")
                    if let error = presence.lastError {
                        Text(verbatim: error).font(Typography.small).foregroundStyle(Palette.ink.opacity(0.8)).padding(.top, 8)
                    }

                    section("Görünüm")
                    if let kind = snap?.kind, AppIconStyle.isSupported {
                        Button {
                            Task { if await AppIconStyle.apply(kind) { iconDone = true } }
                        } label: {
                            HStack(spacing: 14) {
                                AppIconThumb(kind, size: 34)
                                Text(iconDone || AppIconStyle.isCurrent(kind) ? "İkon bu köşenin işareti" : "İkonu köşenin işareti yap")
                                    .font(Typography.serif(18))
                                    .foregroundStyle(Palette.ink)
                                Spacer()
                            }
                            .padding(.vertical, 14)
                            .overlay(alignment: .bottom) { Hairline() }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(PressStyle())
                    }

                    section("Abonelik")
                    rowLabel("Durum", value: subscriptionValue)
                    row("Aboneliği yönet", value: nil) { managingSubscription = true }
                    row("Satın alımları geri yükle", value: nil) { Task { await subs.restore() } }

                    section("Destek")
                    linkRow("Gizlilik Politikası", url: URL(string: "https://getseni.app/privacy")!)
                    linkRow("Kullanım Koşulları", url: URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!)
                    linkRow("Bize yaz", url: URL(string: "mailto:hello@getseni.app")!)

                    section("Hesap")
                    quietAction(leaveTitle) { confirmLeave = true }
                    quietAction("Çıkış yap") { confirmSignOut = true }
                    quietAction("Hesabımı sil") { confirmDelete = true }

                    Text(verbatim: "seni \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")")
                        .font(Typography.mono)
                        .foregroundStyle(Palette.faint)
                        .padding(.top, 34)
                        .padding(.bottom, 40)
                }
                .padding(.horizontal, 28)
            }
        }
        .preferredColorScheme(.dark)
        .presentationBackground(Palette.background)
        .manageSubscriptionsSheet(isPresented: $managingSubscription)
        .onAppear { presence.start() }
        .alert("Adın", isPresented: $editingName) {
            TextField("Adın", text: $nameDraft)
            Button("Kaydet") { Task { await model.setMyName(nameDraft) } }
            Button("Vazgeç", role: .cancel) {}
        }
        .alert("Grubun adı", isPresented: $editingGroupName) {
            TextField("Grubun adı", text: $nameDraft)
            Button("Kaydet") { Task { await model.setGroupName(nameDraft) } }
            Button("Vazgeç", role: .cancel) {}
        }
        .sheet(isPresented: $pickingSince) {
            DatePickSheet(title: "Ne zamandan beri", date: snap?.since ?? Date(),
                          range: Date(timeIntervalSince1970: 0)...Date()) { date in
                Task { await model.setSince(date) }
            }
        }
        .sheet(isPresented: $pickingAlarm) {
            AlarmSheet(seconds: wakeAlarm, tint: model.kind.tint.bloom.color) { seconds in wakeAlarm = seconds }
        }
        .sheet(isPresented: $editingTrackers) {
            if let snap { TrackerEditor(snapshot: snap) { list in Task { await model.setTrackers(list) } } }
        }
        .alert("Uyku ve iş odağı", isPresented: $focusHelp) {
            Button("Tamam", role: .cancel) {}
        } message: {
            Text("Ayarlar › Odak › Uyku (veya İş) › Odak Filtreleri › Filtre Ekle › seni. Odak açılınca \"Uyuyor\" ya da \"Çalışıyor\" olursun, kapanınca kendiliğinden düzelir.")
        }
        .confirmationDialog(leaveTitle, isPresented: $confirmLeave, titleVisibility: .visible) {
            Button("Köşeden çık", role: .destructive) { Task { if await model.leave() { dismiss() } } }
        } message: {
            Text("Köşe diğerleri için devam eder. Sayaçlardaki payın silinir. Aynı anahtarla tekrar katılabilirsin.")
        }
        .confirmationDialog("Çıkış yapılsın mı?", isPresented: $confirmSignOut, titleVisibility: .visible) {
            Button("Çıkış yap", role: .destructive) { Task { await model.signOut(); dismiss() } }
        }
        .confirmationDialog("Hesabın silinsin mi?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Hesabımı kalıcı olarak sil", role: .destructive) { Task { if await model.deleteAccount() { dismiss() } } }
        } message: {
            Text("Adın, durumun, konum bilgin ve sayaçlardaki payın kalıcı olarak silinir. Bu geri alınamaz. Aboneliğin varsa App Store'dan ayrıca iptal etmen gerekir.")
        }
    }

    // MARK: Copy

    private var sinceTitle: LocalizedStringKey { "Ne zamandan beri" }

    private var leaveTitle: LocalizedStringKey { snap?.kind == .crew ? "Gruptan çık" : "Köşeden çık" }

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
            return String(localized: "\(plan) · yenileme \(until.formatted(.dateTime.day().month(.wide)))")
        }
        if let s = snap, s.isPremium(), let until = s.premiumUntil {
            return String(localized: "Köşe açık · bitiş \(until.formatted(.dateTime.day().month(.wide)))")
        }
        return String(localized: "Yok")
    }

    // MARK: Rows

    private func section(_ title: LocalizedStringKey) -> some View {
        Text(title).captionStyle().padding(.top, 34).padding(.bottom, 4)
    }

    private func rowLabel(_ title: LocalizedStringKey, value: String?) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title).font(Typography.serif(18)).foregroundStyle(Palette.ink)
            Spacer(minLength: 12)
            if let value {
                Text(verbatim: value)
                    .font(.system(size: 14))
                    .foregroundStyle(Palette.mute)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
        }
        .padding(.vertical, 14)
        .overlay(alignment: .bottom) { Hairline() }
        .contentShape(Rectangle())
    }

    private func row(_ title: LocalizedStringKey, value: String?, action: @escaping () -> Void) -> some View {
        Button(action: action) { rowLabel(title, value: value) }
            .buttonStyle(PressStyle())
    }

    private func toggleRow(_ title: LocalizedStringKey, isOn: Binding<Bool>, note: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Toggle(isOn: isOn) {
                Text(title).font(Typography.serif(18)).foregroundStyle(Palette.ink)
            }
            .tint(model.kind.tint.mark.color)
            Text(note).font(.system(size: 12)).foregroundStyle(Palette.mute)
        }
        .padding(.vertical, 12)
        .overlay(alignment: .bottom) { Hairline() }
    }

    private func linkRow(_ title: LocalizedStringKey, url: URL) -> some View {
        Link(destination: url) { rowLabel(title, value: nil) }
            .buttonStyle(PressStyle())
    }

    private func quietAction(_ title: LocalizedStringKey, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(Typography.body)
                .foregroundStyle(Palette.ink.opacity(0.85))
                .padding(.vertical, 13)
                .frame(maxWidth: .infinity, alignment: .leading)
                .overlay(alignment: .bottom) { Hairline() }
                .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
    }
}

/// The wake-up alarm, set inside seni (AlarmKit): rings like the Clock app and lets the corner see
/// "alarmına 7 dk var". Every day at the chosen time.
private struct AlarmSheet: View {
    let seconds: Double
    let tint: Color
    let onChange: (Double) -> Void
    @State private var time: Date
    @State private var error: String?
    @Environment(\.dismiss) private var dismiss

    init(seconds: Double, tint: Color, onChange: @escaping (Double) -> Void) {
        self.seconds = seconds
        self.tint = tint
        self.onChange = onChange
        let start = Calendar.current.startOfDay(for: Date())
        _time = State(initialValue: seconds > 0 ? start.addingTimeInterval(seconds) : start.addingTimeInterval(8 * 3600))
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                if seconds > 0 {
                    Button("Kapat") { Task { await apply(nil) } }.foregroundStyle(Palette.mute)
                }
                Spacer()
                Text("Uyandırma alarmı").font(Typography.serif(17)).foregroundStyle(Palette.ink)
                Spacer()
                Button("Kur") { Task { await apply(time) } }
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(Palette.ink)
            }
            .padding(.horizontal, 24)
            .padding(.top, 18)
            DatePicker("", selection: $time, displayedComponents: .hourAndMinute)
                .datePickerStyle(.wheel)
                .labelsHidden()
                .environment(\.locale, Locale(identifier: "tr_TR"))
            Text(verbatim: error ?? String(localized: "Her gün çalar. Uyurken köşendekiler \"alarmına 7 dk var\" görür."))
                .font(.system(size: 12))
                .foregroundStyle(Palette.mute)
                .padding(.horizontal, 24)
        }
        .presentationDetents([.height(340)])
        .presentationBackground(Palette.surface)
        .preferredColorScheme(.dark)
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

/// Choose the corner's trackers again: the same sheet of drawings as onboarding.
struct TrackerEditor: View {
    let snapshot: CornerSnapshot
    let onSave: ([Tracker]) -> Void
    @State private var selected: [Tracker]
    @State private var custom: [Tracker]
    @State private var adding = false
    @State private var newTitle = ""
    @Environment(\.dismiss) private var dismiss

    private let columns = [GridItem(.flexible(), spacing: 0), GridItem(.flexible(), spacing: 0)]

    init(snapshot: CornerSnapshot, onSave: @escaping ([Tracker]) -> Void) {
        self.snapshot = snapshot
        self.onSave = onSave
        let current = snapshot.trackers.map(\.tracker)
        _selected = State(initialValue: current)
        _custom = State(initialValue: current.filter(\.isCustom))
    }

    private var options: [Tracker] { TrackerCatalog.suggestions(for: snapshot.kind) + custom }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Button("Vazgeç") { dismiss() }.foregroundStyle(Palette.mute)
                Spacer()
                Button("Kaydet") {
                    // keep catalog order, then custom ones
                    let ids = Set(selected.map(\.id))
                    onSave(options.filter { ids.contains($0.id) })
                    dismiss()
                }
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(Palette.ink)
                .disabled(selected.isEmpty)
            }
            .padding(.top, 18)
            Text("Neyi\nsayalım?").displayStyle(40).padding(.top, 14)
            ScrollView(showsIndicators: false) {
                LazyVGrid(columns: columns, spacing: 0) {
                    ForEach(Array(options.enumerated()), id: \.element.id) { index, t in
                        let isOn = selected.contains { $0.id == t.id }
                        Button {
                            withAnimation(Motion.ease(0.4)) {
                                if isOn { selected.removeAll { $0.id == t.id } } else { selected.append(t) }
                            }
                        } label: {
                            VStack(spacing: 10) {
                                TrackerArt(for: t, isLit: isOn).frame(height: 60)
                                Text(verbatim: t.title)
                                    .font(Typography.serif(16))
                                    .foregroundStyle(Palette.ink)
                                    .multilineTextAlignment(.center)
                                    .lineLimit(2, reservesSpace: true)
                            }
                            .opacity(isOn ? 1 : 0.3)
                            .padding(.vertical, 16)
                            .padding(.horizontal, 8)
                            .frame(maxWidth: .infinity)
                            .overlay(alignment: .topTrailing) { SelectionDot(isOn: isOn).padding(12) }
                            .overlay(alignment: .top) { Hairline() }
                            .overlay(alignment: .leading) {
                                if !index.isMultiple(of: 2) { Rectangle().fill(Palette.hairline).frame(width: 1).padding(.vertical, 14) }
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(PressStyle())
                    }
                    Button { adding = true } label: {
                        VStack(spacing: 10) {
                            TrackerArt(.pen, isLit: false).frame(height: 60).opacity(0.45)
                            Text("Kendin yaz").font(Typography.serif(16)).foregroundStyle(Palette.mute)
                                .lineLimit(2, reservesSpace: true)
                        }
                        .padding(.vertical, 16)
                        .frame(maxWidth: .infinity)
                        .overlay(alignment: .top) { Hairline() }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(PressStyle())
                }
                .padding(.top, 18)
            }
        }
        .padding(.horizontal, 28)
        .presentationBackground(Palette.background)
        .preferredColorScheme(.dark)
        .alert("Ne sayalım?", isPresented: $adding) {
            TextField("Örn. Kim bulaşığı yıkadı", text: $newTitle)
            Button("Ekle") {
                let title = newTitle.trimmingCharacters(in: .whitespacesAndNewlines)
                if !title.isEmpty {
                    let t = Tracker.custom(title: title)
                    custom.append(t)
                    selected.append(t)
                }
                newTitle = ""
            }
            Button("Vazgeç", role: .cancel) { newTitle = "" }
        }
    }
}
#endif
