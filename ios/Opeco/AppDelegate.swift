import UIKit
import UserNotifications

final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    private var refreshAfterNotificationTap: (() async -> Void)?
    private var pendingNotificationTap = false

    func setNotificationTapRefresh(_ refresh: (() async -> Void)?) {
        refreshAfterNotificationTap = refresh
        if let refresh, pendingNotificationTap {
            pendingNotificationTap = false
            Task { await refresh() }
        }
    }

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        return true
    }

    func application(
        _ application: UIApplication,
        didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data
    ) {
        PushCoordinator.shared.received(deviceToken: deviceToken)
    }

    func application(
        _ application: UIApplication,
        didFailToRegisterForRemoteNotificationsWithError error: Error
    ) {
        PushCoordinator.shared.failed(error)
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        guard response.actionIdentifier == UNNotificationDefaultActionIdentifier else { return }
        guard let refreshAfterNotificationTap else {
            pendingNotificationTap = true
            return
        }
        await refreshAfterNotificationTap()
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        // A status alert has nothing to add while the card is on screen updating itself.
        if notification.request.content.userInfo["kind"] as? String == "status" { return [] }
        return [.banner, .badge, .sound]
    }
}
