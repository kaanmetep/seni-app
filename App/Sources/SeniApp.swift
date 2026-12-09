import SeniDesign
import SeniHome
import SeniPresence
import SwiftUI
import UIKit
import UserNotifications

@main
struct SeniApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @State private var app = AppModel()
    @Environment(\.scenePhase) private var scenePhase

    init() {
        Typography.registerFonts()
        // Resumes only detectors the user already allowed (also on background relaunch from a
        // geofence crossing). Never shows a permission prompt.
        PresenceEngine.shared.start()
    }

    var body: some Scene {
        WindowGroup {
            RootView(app: app)
                .onOpenURL { app.open($0) }
                .onContinueUserActivity(NSUserActivityTypeBrowsingWeb) { activity in
                    if let url = activity.webpageURL { app.open(url) }
                }
                .onAppear { delegate.app = app }
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            PresenceEngine.shared.start()
            Task {
                await app.reload()
                await app.registerPushIfAllowed()
            }
        }
    }
}

/// Push plumbing: the device token goes to the server; a push (status change, league lead) refreshes
/// the corner and the widgets, also in the background.
final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    weak var app: AppModel?

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        return true
    }

    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        Task { @MainActor in app?.didRegister(token: deviceToken) }
    }

    func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
        Task { @MainActor in app?.didFailToRegister(error) }
    }

    func application(_ application: UIApplication, didReceiveRemoteNotification userInfo: [AnyHashable: Any]) async
        -> UIBackgroundFetchResult {
        await app?.corner.refresh()
        CornerModel.reloadWidgets()
        return .newData
    }

    // show pushes while the app is open too, and refresh the screen
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async
        -> UNNotificationPresentationOptions {
        await app?.corner.refresh()
        return [.banner, .sound]
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        if response.notification.request.content.userInfo["seni"] as? String == "setHome" {
            await MainActor.run { app?.openSetupHome() }
            return
        }
        await app?.corner.refresh()
    }
}
