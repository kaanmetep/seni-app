import SeniDesign
import SeniPresence
import SwiftUI

@main
struct SeniApp: App {
    @Environment(\.scenePhase) private var scenePhase

    init() {
        Typography.registerFonts()
        // Resumes only detectors the user already allowed (also on background relaunch from a
        // geofence crossing). Never shows a permission prompt.
        PresenceEngine.shared.start()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { PresenceEngine.shared.start() }
        }
    }
}
