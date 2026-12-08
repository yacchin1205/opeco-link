import SwiftUI
import OSLog

@main
struct OpecoApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var model = AppModel()
    private let linkLogger = Logger(subsystem: "link.opeco.app", category: "LinkReception")

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(model)
                .preferredColorScheme(uiTestColorScheme)
                .onChange(of: model.sessions.unresolvedCount, initial: true) { _, count in
                    PushCoordinator.shared.setDesiredBadgeCount(count)
                }
                .onChange(of: model.isReady, initial: true) { _, ready in
                    let model = model
                    appDelegate.setNotificationTapRefresh(ready ? { [weak model] in
                        await model?.syncAfterNotificationTap()
                    } : nil)
                }
                .onOpenURL { url in
                    linkLogger.info("Received link through onOpenURL")
                    Task { await model.openUniversalLink(url) }
                }
                .onContinueUserActivity(NSUserActivityTypeBrowsingWeb) { activity in
                    linkLogger.info("Received browsing activity through onContinueUserActivity")
                    guard let url = activity.webpageURL else {
                        model.reportError("The browsing activity did not contain a URL. Session joining was not started.")
                        return
                    }
                    Task { await model.openUniversalLink(url) }
                }
        }
    }

    private var uiTestColorScheme: ColorScheme? {
#if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-ui-test-dark-mode") { return .dark }
        if ProcessInfo.processInfo.arguments.contains("-ui-test-light-mode") { return .light }
#endif
        return nil
    }
}
