import Foundation
import SeniCore

/// A signed-in session (Supabase GoTrue).
public struct AuthSession: Codable, Equatable, Sendable {
    public var accessToken: String
    public var refreshToken: String
    public var expiresAt: Date
    public var userID: UUID

    var isFresh: Bool { expiresAt.timeIntervalSinceNow > 60 }
}

/// Errors the user can be shown (Turkish copy lives in `message`).
public enum CloudError: Error, Equatable, Sendable {
    case notSignedIn
    case offline
    case server(String)

    /// Backend error codes raised by the RPCs (see supabase/migrations).
    public var code: String? { if case .server(let c) = self { c } else { nil } }

    public var message: String {
        switch self {
        case .notSignedIn: "Oturumun kapanmış. Tekrar giriş yapman gerekiyor."
        case .offline: "İnternete bağlanamadık. Bağlantını kontrol edip tekrar dene."
        case .server(let code):
            switch code {
            case "invite_not_found": "Bu anahtarı bulamadık. Harfleri kontrol eder misin?"
            case "corner_full": "Burada yer kalmamış."
            case "already_in_corner": "Zaten birine bağlısın. Yenisine katılmak için önce Ayarlar'dan mevcut bağlantından çık."
            case "name_required": "Adını yazmayı unuttun."
            case "too_fast": "Biraz yavaş, kalbi yoracaksın."
            case "not_member": "Buraya katılmamışsın."
            default: "Bir şeyler ters gitti. Birazdan tekrar dene."
            }
        }
    }
}

/// The tiny Supabase client Seni needs: Apple sign-in, token refresh, RPC calls.
/// Used by the app and the widget extension (both read the same session from the shared keychain).
public actor SeniCloud {
    public static let shared = SeniCloud()

    private let sessionStore: SessionStore
    private let urlSession: URLSession
    private var refreshTask: Task<AuthSession, Error>?

    public init(sessionStore: SessionStore = SessionStore(), urlSession: URLSession = .shared) {
        self.sessionStore = sessionStore
        self.urlSession = urlSession
    }

    // MARK: Session

    public var session: AuthSession? { sessionStore.load() }
    public var isSignedIn: Bool { sessionStore.load() != nil }
    public var userID: UUID? { sessionStore.load()?.userID }

    /// Native Sign in with Apple: the identity token + the raw nonce whose SHA-256 was sent to Apple.
    @discardableResult
    public func signInWithApple(idToken: String, rawNonce: String) async throws -> AuthSession {
        try await grant("id_token", body: ["provider": "apple", "id_token": idToken, "nonce": rawNonce])
    }

    #if DEBUG
    /// Test accounts only (Secrets / launch arguments). Never compiled into release builds.
    @discardableResult
    public func signInWithPassword(email: String, password: String) async throws -> AuthSession {
        try await grant("password", body: ["email": email, "password": password])
    }
    #endif

    public func signOut() async {
        if let s = sessionStore.load() {
            var req = request("/auth/v1/logout", method: "POST")
            req.setValue("Bearer \(s.accessToken)", forHTTPHeaderField: "Authorization")
            _ = try? await urlSession.data(for: req)
        }
        sessionStore.clear()
        SnapshotCache.clear()
    }

    /// A valid access token, refreshing it when it is about to expire.
    func validSession() async throws -> AuthSession {
        guard let current = sessionStore.load() else { throw CloudError.notSignedIn }
        if current.isFresh { return current }
        if let refreshTask { return try await refreshTask.value }
        let task = Task { try await grant("refresh_token", body: ["refresh_token": current.refreshToken]) }
        refreshTask = task
        defer { refreshTask = nil }
        do {
            return try await task.value
        } catch CloudError.server {
            // the refresh token was revoked or rotated away: the user must sign in again
            sessionStore.clear()
            throw CloudError.notSignedIn
        }
    }

    private func grant(_ type: String, body: [String: String]) async throws -> AuthSession {
        var req = request("/auth/v1/token?grant_type=\(type)", method: "POST")
        req.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (data, status) = try await send(req)
        guard (200..<300).contains(status) else { throw CloudError.server(Self.errorCode(data) ?? "auth_failed") }
        struct Grant: Decodable {
            let access_token: String
            let refresh_token: String
            let expires_in: Double
            struct User: Decodable { let id: UUID }
            let user: User
        }
        let g = try JSONDecoder().decode(Grant.self, from: data)
        let session = AuthSession(accessToken: g.access_token, refreshToken: g.refresh_token,
                                  expiresAt: Date().addingTimeInterval(g.expires_in), userID: g.user.id)
        sessionStore.save(session)
        return session
    }

    // MARK: RPC

    /// Calls a Postgres function and returns its raw JSON body.
    @discardableResult
    public func rpc(_ name: String, _ args: [String: Any?] = [:]) async throws -> Data {
        let s = try await validSession()
        var req = request("/rest/v1/rpc/\(name)", method: "POST")
        req.setValue("Bearer \(s.accessToken)", forHTTPHeaderField: "Authorization")
        req.httpBody = try JSONSerialization.data(withJSONObject: args.mapValues { $0 ?? NSNull() })
        let (data, status) = try await send(req)
        if status == 401 {
            sessionStore.clear()
            throw CloudError.notSignedIn
        }
        guard (200..<300).contains(status) else { throw CloudError.server(Self.errorCode(data) ?? "http_\(status)") }
        return data
    }

    /// An RPC that is allowed without signing in.
    func anonymousRPC(_ name: String, _ args: [String: Any?]) async throws -> Data {
        var req = request("/rest/v1/rpc/\(name)", method: "POST")
        req.httpBody = try JSONSerialization.data(withJSONObject: args.mapValues { $0 ?? NSNull() })
        let (data, status) = try await send(req)
        guard (200..<300).contains(status) else { throw CloudError.server(Self.errorCode(data) ?? "http_\(status)") }
        return data
    }

    private func request(_ path: String, method: String) -> URLRequest {
        var req = URLRequest(url: URL(string: path, relativeTo: CloudConfig.url)!)
        req.httpMethod = method
        req.timeoutInterval = 20
        req.setValue(CloudConfig.anonKey, forHTTPHeaderField: "apikey")
        req.setValue("Bearer \(CloudConfig.anonKey)", forHTTPHeaderField: "Authorization")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        return req
    }

    private func send(_ req: URLRequest) async throws -> (Data, Int) {
        do {
            let (data, response) = try await urlSession.data(for: req)
            return (data, (response as? HTTPURLResponse)?.statusCode ?? 0)
        } catch {
            throw CloudError.offline
        }
    }

    /// PostgREST puts `raise exception 'code'` into `message`; GoTrue uses `error_code`/`msg`.
    static func errorCode(_ data: Data) -> String? {
        guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        return (obj["message"] as? String) ?? (obj["error_code"] as? String) ?? (obj["msg"] as? String)
    }
}

// MARK: - Typed API

public extension SeniCloud {
    /// The corner of the signed-in user, or nil when they are in none. Also refreshes the widget cache.
    func snapshot() async throws -> CornerSnapshot? {
        let data = try await rpc("corner_snapshot")
        if data.isEmpty || String(data: data, encoding: .utf8) == "null" {
            SnapshotCache.save(nil)
            return nil
        }
        let snap = try CornerSnapshot.decoder().decode(CornerSnapshot.self, from: data)
        SnapshotCache.save(snap)
        return snap
    }

    func createCorner(kind: ConnectionKind, myName: String, since: Date, name: String?, reunion: Date?,
                      trackers: [Tracker]) async throws -> UUID {
        let data = try await rpc("create_corner", [
            "p_kind": kind.rawValue, "p_my_name": myName, "p_since": CornerSnapshot.dayString(since),
            "p_name": name, "p_reunion": reunion.map(CornerSnapshot.dayString),
            "p_trackers": trackers.map(Self.trackerJSON),
        ])
        return try Self.decodeUUID(data)
    }

    struct InvitePeek: Decodable, Equatable, Sendable {
        public let kind: ConnectionKind
        public let name: String?
        public let host: String?
        public let isFull: Bool
    }

    /// Works signed out (the join screen checks the key first).
    func peekInvite(_ code: String) async throws -> InvitePeek? {
        let data = try await anonymousRPC("peek_invite", ["p_code": code])
        if String(data: data, encoding: .utf8) == "null" { return nil }
        return try JSONDecoder().decode(InvitePeek.self, from: data)
    }

    func joinCorner(code: String, myName: String) async throws -> UUID {
        try Self.decodeUUID(try await rpc("join_corner", ["p_code": code, "p_my_name": myName]))
    }

    func leaveCorner(_ corner: UUID) async throws {
        try await rpc("leave_corner", ["p_corner": corner.uuidString])
    }

    func updateCorner(_ corner: UUID, since: Date? = nil, reunion: Date? = nil, clearReunion: Bool = false,
                      name: String? = nil) async throws {
        try await rpc("update_corner", [
            "p_corner": corner.uuidString, "p_since": since.map(CornerSnapshot.dayString),
            "p_reunion": reunion.map(CornerSnapshot.dayString), "p_clear_reunion": clearReunion, "p_name": name,
        ])
    }

    func setMyName(_ name: String) async throws { try await rpc("set_my_name", ["p_name": name]) }

    func setTrackers(_ corner: UUID, _ trackers: [Tracker]) async throws {
        try await rpc("set_trackers", ["p_corner": corner.uuidString, "p_trackers": trackers.map(Self.trackerJSON)])
    }

    @discardableResult
    func bump(_ corner: UUID, tracker: String, delta: Int = 1) async throws -> Int {
        let data = try await rpc("bump_tracker", ["p_corner": corner.uuidString, "p_tracker": tracker, "p_delta": delta])
        return Int(String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)) ?? 0
    }

    /// Marks / unmarks one of my days on a goal. Returns whether it is marked now.
    @discardableResult
    func toggleGoalDay(_ corner: UUID, tracker: String, day: Date) async throws -> Bool {
        let data = try await rpc("toggle_goal_day", ["p_corner": corner.uuidString, "p_tracker": tracker,
                                                     "p_day": GoalWeek.key(day)])
        return String(decoding: data, as: UTF8.self).contains("true")
    }

    func setStatus(_ state: PresenceState, source: PresenceSource, since: Date? = nil, battery: Double? = nil,
                   charging: Bool? = nil, nextAlarm: Date? = nil) async throws {
        try await rpc("set_status", [
            "p_state": state.rawValue, "p_source": source.rawValue,
            "p_since": since.map { ISO8601DateFormatter().string(from: $0) },
            "p_battery": battery, "p_charging": charging,
            "p_next_alarm": nextAlarm.map { ISO8601DateFormatter().string(from: $0) },
        ])
    }

    func setSteps(_ steps: Int, day: Date = Date()) async throws {
        try await rpc("set_steps", ["p_steps": steps, "p_day": CornerSnapshot.dayString(day)])
    }

    func setLocation(latitude: Double, longitude: Double) async throws {
        try await rpc("set_location", ["p_lat": latitude, "p_lon": longitude])
    }

    func clearLocation() async throws { try await rpc("clear_location") }

    /// "Bize yaz": the message plus a technical summary the app gathered (never coordinates).
    @discardableResult
    func sendSupport(topic: String, message: String, diagnostics: [String: Any]) async throws -> Int {
        let data = try await rpc("send_support", ["p_topic": topic, "p_message": message, "p_diagnostics": diagnostics])
        return Int(String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)) ?? 0
    }


    func setPushToken(_ token: String, sandbox: Bool) async throws {
        try await rpc("set_push_token", ["p_token": token, "p_sandbox": sandbox])
    }

    func setPremium(_ corner: UUID, until: Date) async throws {
        try await rpc("set_premium", ["p_corner": corner.uuidString, "p_until": ISO8601DateFormatter().string(from: until)])
    }

    func deleteAccount() async throws {
        try await rpc("delete_my_account")
        sessionStore.clear()
        SnapshotCache.clear()
    }

    private static func trackerJSON(_ t: Tracker) -> [String: Any] {
        ["id": t.id, "title": t.title, "style": t.style.rawValue, "isCustom": t.isCustom]
    }

    private static func decodeUUID(_ data: Data) throws -> UUID {
        let raw = String(decoding: data, as: UTF8.self).trimmingCharacters(in: CharacterSet(charactersIn: "\" \n"))
        guard let id = UUID(uuidString: raw) else { throw CloudError.server("bad_response") }
        return id
    }
}
