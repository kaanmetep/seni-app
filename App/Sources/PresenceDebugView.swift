#if DEBUG
import SeniCore
import SeniDesign
import SeniPresence
import SwiftUI

/// Debug-only panel to exercise the presence layer by hand. Not product UI.
struct PresenceDebugView: View {
    @State private var engine = PresenceEngine.shared
    @State private var alarmNote: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("Durum testi").font(Typography.serif(30)).foregroundStyle(Palette.ink)
                Text(verbatim: summary).font(Typography.body).foregroundStyle(Palette.ink)
                Text(verbatim: details).font(Typography.mono).foregroundStyle(Palette.mute)
                if let error = engine.lastError {
                    Text(verbatim: error).font(Typography.small).foregroundStyle(Palette.Neon.glow)
                }
                Hairline()
                section("Ev")
                row("Evi burası yap") { Task { await engine.setHomeHere() } }
                row("Evi sil") { engine.clearHome() }
                section("Hareket")
                row("Hareketi aç") { engine.enableMotion() }
                section("Elle (Kestirmeler ile aynı)")
                row("Evdeyim") { engine.setManual(.home) }
                row("Dışarıdayım") { engine.setManual(.out) }
                row("Uyandım") { engine.markAwake() }
                section("Odak (taklit)")
                row("Uyku açıldı") { engine.focusChanged(.sleep) }
                row("İş açıldı") { engine.focusChanged(.work) }
                row("Odak kapandı") { engine.focusChanged(.off) }
                section("Alarm (iOS 26+)")
                row("2 dk sonra alarm kur") { scheduleAlarm() }
                row("Alarmları sil") { if #available(iOS 26.0, *) { WakeAlarmService.shared.cancelAll() } }
                if let alarmNote { Text(verbatim: alarmNote).font(Typography.small).foregroundStyle(Palette.mute) }
                Hairline()
                row("Hepsini sıfırla") { engine.reset() }
            }
            .padding(28)
        }
        .background(Palette.background)
        .onAppear { engine.start() }
    }

    private var summary: String {
        guard let s = engine.status else { return "Henüz durum yok." }
        var line = "\(s.state.title) · \(s.source == .manual ? "elle" : "otomatik")"
        if let level = s.batteryLevel { line += " · %\(Int(level * 100))" }
        if let alarm = s.nextAlarm, let phrase = WakeAlarmTime.countdownPhrase(to: alarm, now: Date()) { line += " · \(phrase)" }
        return line
    }

    private var details: String {
        let s = engine.signals
        return [
            "konum izni: \(engine.locationAccess)  hareket izni: \(engine.motionAccess)",
            "ev: \(engine.home == nil ? "yok" : "kayıtlı")  içeride: \(s.place.map { "\($0.isHome)" } ?? "-")",
            "hareket: \(s.motion.map { "\($0.activity.rawValue)\($0.isConfident ? "" : " (düşük)")" } ?? "-")",
            "odak: \(s.focus?.mode.rawValue ?? "-")  elle: \(s.manual?.state.title ?? "-")",
            "since: \(engine.status.map { $0.since.formatted(date: .omitted, time: .shortened) } ?? "-")",
        ].joined(separator: "\n")
    }

    private func section(_ title: String) -> some View {
        Text(verbatim: title.uppercased(with: Locale(identifier: "tr_TR")))
            .font(Typography.caption).foregroundStyle(Palette.faint).padding(.top, 6)
    }

    private func row(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(verbatim: title).font(Typography.button).foregroundStyle(Palette.ink)
        }
        .buttonStyle(PressStyle())
    }

    private func scheduleAlarm() {
        guard #available(iOS 26.0, *) else { alarmNote = "iOS 26 gerekiyor."; return }
        Task {
            let service = WakeAlarmService.shared
            guard await service.requestAuthorization() else { alarmNote = "Alarm izni yok."; return }
            do {
                try await service.schedule(at: Date().addingTimeInterval(120), tint: Palette.Neon.bloom)
                alarmNote = "Kuruldu."
            } catch {
                alarmNote = "Kurulamadı: \(error.localizedDescription)"
            }
        }
    }
}
#endif
