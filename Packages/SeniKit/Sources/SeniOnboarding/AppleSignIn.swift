import AuthenticationServices
import CryptoKit
import SeniCloud
import SeniDesign
import SwiftUI

/// Sign in with Apple, styled to sit in the house look (white pill, Apple's own button so it
/// passes review), plus the nonce dance Supabase needs. In DEBUG builds launched with
/// `-seniTestUser email password` it signs in with that test account instead (simulator E2E).
struct AppleSignInButton: View {
    var label: SignInWithAppleButton.Label = .continue
    /// Called with the signed-in session, or an error message to show.
    let onResult: (Result<AuthSession, CloudError>) -> Void

    @State private var rawNonce = AppleSignInButton.randomNonce()

    var body: some View {
        #if DEBUG
        if let test = Self.testUser {
            PillButton(.filled, action: { signInTest(test) }) {
                Label { Text(verbatim: "Test hesabıyla devam et") } icon: { Image(systemName: "apple.logo") }
            }
        } else {
            appleButton
        }
        #else
        appleButton
        #endif
    }

    private var appleButton: some View {
        SignInWithAppleButton(label) { request in
            rawNonce = Self.randomNonce()
            request.requestedScopes = [.fullName]
            request.nonce = Self.sha256(rawNonce)
        } onCompletion: { result in
            switch result {
            case .success(let auth):
                guard let credential = auth.credential as? ASAuthorizationAppleIDCredential,
                      let tokenData = credential.identityToken,
                      let token = String(data: tokenData, encoding: .utf8) else {
                    onResult(.failure(.server("apple_no_token")))
                    return
                }
                let nonce = rawNonce
                Task {
                    do {
                        let session = try await SeniCloud.shared.signInWithApple(idToken: token, rawNonce: nonce)
                        onResult(.success(session))
                    } catch let error as CloudError {
                        onResult(.failure(error))
                    } catch {
                        onResult(.failure(.offline))
                    }
                }
            case .failure(let error):
                // the user closing the sheet is not an error worth showing
                if (error as? ASAuthorizationError)?.code == .canceled { return }
                onResult(.failure(.server("apple_failed")))
            }
        }
        .signInWithAppleButtonStyle(.white)
        .frame(height: 56)
        .clipShape(Capsule())
    }

    #if DEBUG
    static var testUser: (String, String)? {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-seniTestUser"), i + 2 < args.count else { return nil }
        return (args[i + 1], args[i + 2])
    }

    private func signInTest(_ user: (String, String)) {
        Task {
            do {
                onResult(.success(try await SeniCloud.shared.signInWithPassword(email: user.0, password: user.1)))
            } catch let error as CloudError {
                onResult(.failure(error))
            } catch {
                onResult(.failure(.offline))
            }
        }
    }
    #endif

    static func randomNonce(length: Int = 32) -> String {
        let charset = Array("0123456789ABCDEFGHIJKLMNOPQRSTUVXYZabcdefghijklmnopqrstuvwxyz-._")
        var bytes = [UInt8](repeating: 0, count: length)
        _ = SecRandomCopyBytes(kSecRandomDefault, length, &bytes)
        return String(bytes.map { charset[Int($0) % charset.count] })
    }

    static func sha256(_ input: String) -> String {
        SHA256.hash(data: Data(input.utf8)).map { String(format: "%02x", $0) }.joined()
    }
}
