#if os(iOS)
import SeniCloud
import SeniCore
import SeniDesign
import SwiftUI

/// "Bize yaz": one field for what happened, an optional address to answer to, and the phone's
/// state attached by itself (shown on request, so nothing is sent unseen). Sent to our own
/// table; if that fails (offline, rate limit) the same text opens in Mail instead.
struct SupportSheet: View {
    let topic: String
    let diagnostics: () -> [String: Any]

    private enum Phase: Equatable { case writing, sending, sent, failed }

    @State private var message = ""
    @State private var email = ""
    @State private var phase: Phase = .writing
    @State private var showsAttached = false
    @FocusState private var focused: Bool
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.neonTint) private var tint

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                SheetHeader(title: phase == .sent ? "Aldık." : "Bize yaz.",
                            subtitle: phase == .sent ? nil : "Ne olduğunu kısaca anlatman yeter. Telefonunun izin durumunu biz ekliyoruz.")
                if phase == .sent { sent } else { form }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 24)
        }
        .scrollDismissesKeyboard(.interactively)
        .seniSheet([.large])
        .onAppear { focused = true }
        .animation(Motion.ease(0.45), value: phase)
    }

    private var form: some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack(alignment: .topLeading) {
                if message.isEmpty {
                    Text("Örn. Eve geldim ama “Dışarıda” görünüyor.")
                        .font(.system(size: 16))
                        .foregroundStyle(Palette.faint)
                        .padding(.top, 8)
                        .padding(.leading, 5)
                }
                TextEditor(text: $message)
                    .focused($focused)
                    .font(.system(size: 16))
                    .foregroundStyle(Palette.ink)
                    .scrollContentBackground(.hidden)
                    .frame(minHeight: 130)
            }
            .tile(padding: 12, radius: 20)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 22)

            TextField("", text: $email, prompt: Text("E-postan (istersen, sana buradan dönelim)").foregroundStyle(Palette.faint))
                .keyboardType(.emailAddress)
                .textContentType(.emailAddress)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .font(.system(size: 15))
                .foregroundStyle(Palette.ink)
                .padding(.horizontal, 16)
                .frame(height: 50)
                .background(TileSurface(radius: 18))
                .padding(.top, 10)

            Button { showsAttached.toggle() } label: {
                HStack(spacing: 6) {
                    Image(systemName: "paperclip").font(.system(size: 12))
                    Text(showsAttached ? "Eklenenleri gizle" : "Neleri ekliyoruz?")
                        .font(.system(size: 13))
                    Spacer()
                }
                .foregroundStyle(Palette.mute)
                .frame(height: 40)
            }
            .buttonStyle(TilePressStyle())
            .padding(.top, 6)

            if showsAttached {
                Text(verbatim: attachedText)
                    .font(Typography.mono)
                    .foregroundStyle(Palette.mute)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
                    .tile(padding: 12, radius: 16)
                    .fixedSize(horizontal: false, vertical: true)
                    .transition(.opacity)
                Text("Konumun, isimlerin ve mesajların gitmez.")
                    .font(.system(size: 12))
                    .foregroundStyle(Palette.mute)
                    .padding(.top, 6)
            }

            if phase == .failed {
                Text("Şu an gönderemedik. Aynı mesajı Mail'de açalım mı?")
                    .font(.system(size: 13.5))
                    .foregroundStyle(tint.mark.color)
                    .padding(.top, 14)
            }

            PrimaryButton(phase == .failed ? String(localized: "Mail'de aç") : String(localized: "Gönder"),
                          isBusy: phase == .sending) {
                phase == .failed ? openMail() : send()
            }
            .opacity(message.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0.4 : 1)
            .disabled(message.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            .padding(.top, 22)
        }
    }

    private var sent: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(email.isEmpty
                 ? "Teşekkürler. Bakıp düzeltiyoruz; bir şey sormamız gerekirse uygulamadan haber veririz."
                 : "Teşekkürler. Bakıp \(email) adresine yazacağız.")
                .font(Typography.body)
                .foregroundStyle(Palette.mute)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 14)
            PrimaryButton(String(localized: "Tamam")) { dismiss() }
                .padding(.top, 14)
        }
    }

    // MARK: Sending

    private var payload: [String: Any] {
        var d = diagnostics()
        let mail = email.trimmingCharacters(in: .whitespacesAndNewlines)
        if !mail.isEmpty { d["reply_to"] = mail }
        return d
    }

    private var attachedText: String {
        let d = diagnostics()
        var lines: [String] = []
        for key in ["app", "ios", "model", "step", "phase"] { if let v = d[key] { lines.append("\(key): \(v)") } }
        if let issues = d["issues"] as? [String] { lines.append("sorunlar: \(issues.isEmpty ? "yok" : issues.joined(separator: ", "))") }
        if let facts = d["facts"] as? [String: String] {
            lines += facts.keys.sorted().map { "\($0): \(facts[$0] ?? "")" }
        }
        return lines.joined(separator: "\n")
    }

    private func send() {
        focused = false
        phase = .sending
        let text = message.trimmingCharacters(in: .whitespacesAndNewlines)
        let body = payload
        Task {
            do {
                try await SeniCloud.shared.sendSupport(topic: topic, message: text, diagnostics: body)
                SetupLog().add("destek mesajı gönderildi")
                phase = .sent
                Haptics.softBeat()
            } catch {
                SetupLog().add("destek mesajı gönderilemedi: \(error)")
                phase = .failed
            }
        }
    }

    private func openMail() {
        let body = message + "\n\n—\n" + attachedText
        var parts = URLComponents()
        parts.scheme = "mailto"
        parts.path = "hello@getseni.app"
        parts.queryItems = [URLQueryItem(name: "subject", value: "seni destek"), URLQueryItem(name: "body", value: body)]
        if let url = parts.url { openURL(url) }
    }
}
#endif
