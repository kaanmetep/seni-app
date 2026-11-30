import SeniCloud
import SeniCore
import SeniDesign
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// "Davet kodum var": the invited person's short way in. No paywall here: the corner's
/// subscription covers them.
///   1. the key ("Anahtarını yaz.")
///   2. who is waiting ("Kaan seni bekliyor."), their name, Sign in with Apple → joined.
struct JoinFlow: View {
    @Bindable var model: OnboardingModel
    @State private var code = ""
    @State private var peek: SeniCloud.InvitePeek?
    @State private var name = ""
    @State private var isChecking = false
    @State private var isSignedIn = false
    @FocusState private var focus: Field?

    private enum Field { case code, name }

    var body: some View {
        ZStack {
            if let peek {
                welcome(peek)
                    .transition(Motion.screen)
            } else {
                keyScreen
                    .transition(Motion.screen)
            }
        }
        .padding(.horizontal, 28)
        .onAppear {
            if let pending = model.pendingJoinCode {
                code = Self.clean(pending)
                model.pendingJoinCode = nil
                if code.count == 8 { Task { await check() } }
            }
        }
        .task { isSignedIn = await SeniCloud.shared.isSignedIn }
    }

    // MARK: 1. Key

    private var keyScreen: some View {
        VStack(alignment: .leading, spacing: 0) {
            topBar { withAnimation(Motion.ease(0.5)) { model.isJoining = false } }
            Title("Anahtarını\nyaz.", size: 46)
                .padding(.top, 14)
                .rise(1)
            Text("Sana gönderilen 8 karakterlik anahtar. Linkten geldiysen zaten yazılı.")
                .font(Typography.body)
                .foregroundStyle(Palette.mute)
                .padding(.top, 10)
                .rise(2)
            KeyCells(code: code, isFocused: focus == .code)
                .background {
                    // the real field, invisible: the cells draw what it holds
                    TextField("", text: Binding(get: { code }, set: { code = Self.clean($0) }))
                        .focused($focus, equals: .code)
                        .keyInput()
                        .submitLabel(.go)
                        .onSubmit { Task { await check() } }
                        .opacity(0.02)
                        .accessibilityLabel(Text("Anahtar"))
                }
                .contentShape(Rectangle())
                .onTapGesture { focus = .code }
                .padding(.top, 36)
                .rise(3)
            HStack(spacing: 14) {
                TextAction("Yapıştır") {
                    #if canImport(UIKit)
                    if let text = UIPasteboard.general.string { code = Self.clean(text) }
                    #endif
                }
                if isChecking { ProgressView().tint(Palette.mute).scaleEffect(0.8) }
            }
            .padding(.top, 16)
            .rise(4)
            errorLine
            Spacer()
            HStack {
                Spacer()
                GoButton(isEnabled: code.count == 8 && !isChecking) { Task { await check() } }
            }
            .padding(.bottom, 12)
            .rise(4)
        }
        .onAppear { focus = .code }
        // all eight in: check right away, no extra tap
        .onChange(of: code) { old, new in
            if new.count == 8, old.count < 8 { Task { await check() } }
            if new.count < 8, model.errorText != nil { model.errorText = nil }
        }
        .sensoryFeedback(.error, trigger: model.errorText) { _, new in new != nil }
    }

    private func check() async {
        guard code.count == 8, !isChecking else { return }
        isChecking = true
        model.errorText = nil
        defer { isChecking = false }
        do {
            guard let found = try await SeniCloud.shared.peekInvite(code) else {
                model.errorText = CloudError.server("invite_not_found").message
                return
            }
            if found.isFull {
                model.errorText = CloudError.server("corner_full").message
                return
            }
            focus = nil
            withAnimation(.smooth(duration: 0.6)) { model.wheelPosition = CGFloat(found.kind.wheelIndex) }
            withAnimation(Motion.ease(0.5)) { peek = found }
            try? await Task.sleep(for: .milliseconds(700))
            focus = .name
        } catch let error as CloudError {
            model.errorText = error.message
        } catch {
            model.errorText = CloudError.offline.message
        }
    }

    // MARK: 2. Welcome

    private func welcome(_ peek: SeniCloud.InvitePeek) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            topBar { withAnimation(Motion.ease(0.5)) { self.peek = nil } }
            ThreadMark(peek.kind.figure, delay: 0.2, duration: 1.8)
                .padding(.horizontal, -28)
                .rise(0)
            Title(verbatim: Self.waitingTitle(peek), size: 44)
                .padding(.top, 4)
                .rise(1)
            VStack(alignment: .leading, spacing: 8) {
                TileCaption("Senin adın")
                TextField(text: $name) { Text("Adın").foregroundStyle(Palette.faint) }
                    .font(Typography.serif(28))
                    .foregroundStyle(Palette.ink)
                    .tint(Palette.ink)
                    .focused($focus, equals: .name)
                    .submitLabel(.done)
                    .onSubmit { focus = nil }
                    .onChange(of: name) { _, new in if new.count > 40 { name = String(new.prefix(40)) } }
            }
            .tile(padding: 18, glow: 0.6, glowAt: .topTrailing, radius: 22)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, -8)
            .padding(.top, 26)
            .rise(2)
            errorLine
            Spacer()
            Group {
                if isSignedIn {
                    PillButton(.filled, action: { Task { await join() } }) { Text("Katıl") }
                } else {
                    AppleSignInButton { result in
                        switch result {
                        case .success:
                            isSignedIn = true
                            Task { await join() }
                        case .failure(let error):
                            model.errorText = error.message
                        }
                    }
                }
            }
            .disabled(name.trimmed.isEmpty || model.isWorking)
            .opacity(name.trimmed.isEmpty ? 0.4 : 1)
            .overlay {
                if model.isWorking {
                    Capsule().fill(Palette.background.opacity(0.55))
                    ProgressView().tint(Palette.ink)
                }
            }
            .padding(.bottom, 8)
            .rise(3)
            LegalLinks()
                .frame(maxWidth: .infinity)
                .padding(.bottom, 14)
                .rise(4)
        }
    }

    private func join() async {
        let name = name.trimmed
        guard !name.isEmpty, !model.isWorking else { return }
        model.isWorking = true
        model.errorText = nil
        defer { model.isWorking = false }
        do {
            _ = try await SeniCloud.shared.joinCorner(code: code, myName: name)
            model.draft.myName = name
            _ = try? await SeniCloud.shared.snapshot()
            model.finish()
        } catch let error as CloudError {
            model.errorText = error.message
        } catch {
            model.errorText = CloudError.offline.message
        }
    }

    static func waitingTitle(_ peek: SeniCloud.InvitePeek) -> String {
        if peek.kind == .crew, let group = peek.name, !group.isEmpty {
            return String(localized: "\(group)\nseni bekliyor.")
        }
        if let host = peek.host, !host.isEmpty {
            return String(localized: "\(host)\nseni bekliyor.")
        }
        return String(localized: "Biri seni\nbekliyor.")
    }

    // MARK: Pieces

    private func topBar(back: @escaping () -> Void) -> some View {
        HStack {
            Button(action: { model.errorText = nil; back() }) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 15, weight: .regular))
                    .foregroundStyle(Palette.mute)
                    .frame(width: 30, height: 44, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PressStyle())
            .accessibilityLabel(Text("Geri"))
            Spacer()
            Wordmark(size: 21).rise(0)
        }
        .frame(height: 40)
    }

    @ViewBuilder
    private var errorLine: some View {
        if let error = model.errorText {
            Text(verbatim: error)
                .font(Typography.small)
                .foregroundStyle(Palette.ink.opacity(0.85))
                .padding(.top, 14)
                .transition(.opacity)
        }
    }

    /// Uppercase, only the key alphabet, max 8.
    static func clean(_ raw: String) -> String {
        let allowed = Set("ABCDEFGHJKMNPQRSTUVWXYZ23456789")
        var s = raw.uppercased(with: Locale(identifier: "en_US_POSIX"))
        // links look like https://getseni.app/j/ABCDEFGH or seni://j/ABCDEFGH
        if let range = s.range(of: "/J/") { s = String(s[range.upperBound...]) }
        return String(s.filter { allowed.contains($0) }.prefix(8))
    }
}

/// The key as eight soft cells in two groups of four; the next empty cell glows while typing.
private struct KeyCells: View {
    let code: String
    let isFocused: Bool
    @Environment(\.neonTint) private var tint

    var body: some View {
        let chars = Array(code)
        HStack(spacing: 12) {
            ForEach(0..<2, id: \.self) { group in
                HStack(spacing: 6) {
                    ForEach(0..<4, id: \.self) { j in
                        let i = group * 4 + j
                        cell(i < chars.count ? String(chars[i]) : nil, isNext: isFocused && i == chars.count)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity)
        .animation(Motion.ease(0.3), value: code)
    }

    private func cell(_ char: String?, isNext: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        return ZStack {
            shape.fill(LinearGradient(colors: [Palette.tileTop, Palette.tileBottom], startPoint: .top, endPoint: .bottom))
            shape.strokeBorder(isNext ? tint.glow.color.opacity(0.7) : Palette.tileEdgeLit, lineWidth: 1)
            if let char {
                Text(verbatim: char)
                    .font(Typography.serif(25))
                    .foregroundStyle(Palette.ink)
                    .transition(.opacity.combined(with: .scale(scale: 0.9)))
            } else if isNext {
                Capsule().fill(tint.mark.color).frame(width: 2, height: 22)
                    .shadow(color: tint.glow.color, radius: 4)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 56)
        .shadow(color: isNext ? tint.glow.color.opacity(0.3) : .clear, radius: 10)
    }
}

private extension View {
    @ViewBuilder func keyInput() -> some View {
        #if os(iOS)
        textInputAutocapitalization(.characters).autocorrectionDisabled().keyboardType(.asciiCapable)
        #else
        self
        #endif
    }
}
