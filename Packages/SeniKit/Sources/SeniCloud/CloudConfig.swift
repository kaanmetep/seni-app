import Foundation

/// Where the backend lives. The anon (publishable) key is meant to ship inside the app:
/// every table is behind row-level security and every write goes through a checked RPC.
/// The service-role key never leaves `Secrets/`.
public enum CloudConfig {
    public static let url = URL(string: "https://mgkjcelnselpbovpqlmm.supabase.co")!
    public static let anonKey = "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Im1na2pjZWxuc2VscGJvdnBxbG1tIiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTYwMDUyMzIsImV4cCI6MjExMTU4MTIzMn0.W6WrchpePOWerobJFZ1ncJVN5MrlQQwf9kHDyJJ1-Cc"

    /// Shared between the app and the widget extension (snapshot cache, session).
    public static let appGroup = "group.app.getseni.ios"
}
