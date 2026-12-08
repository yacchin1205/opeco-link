import AppKit
import XCTest

final class MenuBarFlowUITests: XCTestCase {
    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    func testSessionSyncRecoversWithoutClearingOperationError() {
        checkSyncRecovery(shared: false)
    }

    func testSharedSyncRecoversDuringPeriodicRefresh() {
        checkSyncRecovery(shared: true)
    }

    private func checkSyncRecovery(shared: Bool) {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-test-session-history", "-ui-test-sync-recovery", "-ui-test-response-error"]
        if shared { app.launchArguments.append("-ui-test-shared-sync-error") }
        app.launch()
        let status = app.menuBars.statusItems["opeco, sync error"]
        XCTAssertTrue(status.waitForExistence(timeout: 10))
        status.click()
        let syncError = app.staticTexts[shared ? "shared-sync-error" : "session-sync-error"]
        XCTAssertTrue(syncError.waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["error-message"].exists)
        attachScreenshot(named: "sync-01-failed", app: app)
        app.buttons["Yes"].click()
        let operationError = app.staticTexts["error-message"]
        XCTAssertTrue(operationError.waitForExistence(timeout: 5))
        let failure = operationError.label
        XCTAssertTrue(syncError.exists)
        attachScreenshot(named: "sync-02-operation-failed", app: app)
        app.buttons["Restore test connection"].click()
        wait(for: [absence(of: syncError)], timeout: 10)
        XCTAssertTrue(app.staticTexts["Current"].waitForExistence(timeout: 5))
        XCTAssertEqual(operationError.label, failure)
        XCTAssertTrue(app.staticTexts["Continue the meeting?"].exists)
        attachScreenshot(named: "sync-03-recovered-operation-error-retained", app: app)
    }

    func testResponseAndFeedbackCommandsCompleteInTheUI() {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-test-session-history"]
        app.launch()
        let status = app.menuBars.statusItems["opeco, 3 unresolved items"]
        XCTAssertTrue(status.waitForExistence(timeout: 5))
        status.click()
        // The fixture's status was set three minutes before launch.
        XCTAssertEqual(app.staticTexts["session-status-time"].value as? String, "3m ago")
        attachScreenshot(named: "command-before-response", app: app)
        app.buttons["Yes"].click()
        wait(for: [absence(of: app.staticTexts["Continue the meeting?"])], timeout: 5)
        XCTAssertTrue(app.staticTexts["Response sent"].exists)
        // Sending the response set the status here, just now.
        XCTAssertTrue((app.staticTexts["session-status-time"].value as? String)?.hasSuffix("s ago") == true)
        attachScreenshot(named: "command-response-saved", app: app)
        app.buttons["Send a Message"].click()
        let editor = app.textFields["mac-message-editor"]
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        editor.click()
        editor.typeText("Message through the command queue")
        attachScreenshot(named: "command-feedback-ready", app: app)
        app.buttons["Send"].click()
        wait(for: [absence(of: editor)], timeout: 5)
        XCTAssertFalse(app.staticTexts["error-message"].exists)
        attachScreenshot(named: "command-feedback-completed", app: app)
    }

    func testFeedbackCommandFailureKeepsComposerAndShowsError() {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-test-session-history", "-ui-test-photo-message", "-ui-test-response-error"]
        app.launch()
        let status = app.menuBars.statusItems["opeco, no unresolved items"]
        XCTAssertTrue(status.waitForExistence(timeout: 5))
        status.click()
        let compose = app.buttons["Send a Message"]
        XCTAssertTrue(compose.waitForExistence(timeout: 5))
        XCTAssertTrue(compose.isHittable)
        compose.click()
        let editor = app.textFields["mac-message-editor"]
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        editor.click()
        editor.typeText("Keep this message on failure")
        app.buttons["Send"].click()
        XCTAssertTrue(app.staticTexts["error-message"].waitForExistence(timeout: 5))
        XCTAssertTrue(editor.exists)
        XCTAssertFalse(app.buttons["Send"].isEnabled)
        attachScreenshot(named: "command-feedback-failed", app: app)
    }

    func testRemoveDeviceThenPrepareGroupJoinThroughCommands() {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-test-device-addition-approval"]
        app.launch()
        XCTAssertTrue(app.buttons["Add Device"].waitForExistence(timeout: 5))
        app.buttons["Add Device"].click()
        wait(for: [absence(of: app.staticTexts["Add a Device?"])], timeout: 5)
        let status = app.menuBars.statusItems["opeco, 3 unresolved items"]
        XCTAssertTrue(status.waitForExistence(timeout: 5))
        status.click()
        app.buttons["Manage group"].click()
        XCTAssertTrue(app.buttons["Remove"].waitForExistence(timeout: 5))
        attachScreenshot(named: "command-two-devices", app: app)
        app.buttons["Remove"].click()
        app.sheets.buttons["Remove Device"].click()
        wait(for: [absence(of: app.buttons["Remove"])], timeout: 5)
        attachScreenshot(named: "command-device-removed", app: app)
        app.buttons["Add This Mac to Another Group"].click()
        app.sheets.buttons["Remove and Continue"].click()
        XCTAssertTrue(app.staticTexts["On a device already in that group, scan this QR code."].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Share Link"].exists)
        attachScreenshot(named: "command-group-request-created", app: app)
    }

    func testLeaveGroupThroughCommand() {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-test-device-addition-approval"]
        app.launch()
        XCTAssertTrue(app.buttons["Add Device"].waitForExistence(timeout: 5))
        app.buttons["Add Device"].click()
        wait(for: [absence(of: app.staticTexts["Add a Device?"])], timeout: 5)
        let status = app.menuBars.statusItems["opeco, 3 unresolved items"]
        XCTAssertTrue(status.waitForExistence(timeout: 5))
        status.click()
        app.buttons["Manage group"].click()
        let leave = app.buttons["Remove This Mac from the Group"]
        XCTAssertTrue(leave.waitForExistence(timeout: 5))
        attachScreenshot(named: "command-before-leave", app: app)
        leave.click()
        app.sheets.buttons["Remove from Group"].click()
        wait(for: [absence(of: leave)], timeout: 5)
        XCTAssertFalse(app.staticTexts["error-message"].exists)
        attachScreenshot(named: "command-left-group", app: app)
    }

    func testRecoverableStartupFailureShowsWarningAndCanReset() {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-test-recoverable-startup-error"]
        app.launch()

        let warningItem = app.menuBars.statusItems["opeco, sync error"]
        XCTAssertTrue(warningItem.waitForExistence(timeout: 5))
        attachScreenshot(named: "40-sync-error-menu-bar-warning", app: app)
        warningItem.click()

        XCTAssertTrue(app.staticTexts["Unable to start"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["The saved opeco data on this device can no longer be opened."].exists)
        let erase = app.buttons["Erase Saved Data"]
        XCTAssertTrue(erase.isHittable)
        XCTAssertFalse(app.buttons["Add Session"].isEnabled)
        XCTAssertFalse(app.buttons["Manage group"].isEnabled)
        attachScreenshot(named: "41-recoverable-startup-error", app: app)

        erase.click()
        XCTAssertTrue(app.staticTexts["UI improvement test"].waitForExistence(timeout: 5))
        attachScreenshot(named: "42-recovered-after-erasing-data", app: app)
        XCTAssertTrue(app.menuBars.statusItems["opeco, 3 unresolved items"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["Unable to start"].exists)
    }

    func testSessionRemainsAfterItsSigningDeviceLeavesTheGroup() {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-test-mixed-session-inheritance"]
        app.launch()

        let statusItem = app.menuBars.statusItems["opeco, no unresolved items"]
        XCTAssertTrue(statusItem.waitForExistence(timeout: 5))
        statusItem.click()
        XCTAssertTrue(app.staticTexts["Authenticated v4 session"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Session retained after signer removal"].exists)
        XCTAssertFalse(app.staticTexts["Legacy v3 session"].exists)
        XCTAssertFalse(app.staticTexts["Unable to start"].exists)
        attachScreenshot(named: "43-session-retained-after-signer-removal", app: app)
    }

    func testEmptyStateUsesOpecoOutline() {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-test-session-history", "-ui-test-empty-sessions"]
        app.launch()

        let statusItem = app.menuBars.statusItems["opeco, no unresolved items"]
        XCTAssertTrue(statusItem.waitForExistence(timeout: 5))
        statusItem.click()

        XCTAssertTrue(app.images["opeco-empty-outline"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["No sessions"].exists)
        XCTAssertTrue(app.staticTexts["Open or paste a one-shot link shown by opeco."].exists)
        attachScreenshot(named: "44-opeco-empty-state", app: app)
    }

    func testNotificationHistoryAndRequestDismissalFromMenuBar() {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-test-session-history", "-ui-test-slow-dismiss"]
        app.launch()

        let statusItem = app.menuBars.statusItems["opeco, 3 unresolved items"]
        XCTAssertTrue(statusItem.waitForExistence(timeout: 5))
        attachScreenshot(named: "00-menu-bar-count", app: app)
        statusItem.click()

        XCTAssertTrue(app.staticTexts["UI improvement test"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["First accumulated notice"].exists)
        XCTAssertTrue(app.staticTexts["Second accumulated notice"].exists)
        XCTAssertTrue(app.staticTexts["Continue the meeting?"].exists)
        XCTAssertTrue(app.staticTexts["3 unresolved items"].exists)
        attachScreenshot(named: "01-menu-bar-session", app: app)
        XCTAssertTrue(app.staticTexts["20m ago"].exists)

        let notificationButtons = app.buttons.matching(identifier: "Dismiss Notification")
        let firstDismiss = notificationButtons.element(boundBy: 0)
        firstDismiss.click()
        XCTAssertFalse(firstDismiss.isEnabled)
        XCTAssertEqual(firstDismiss.value as? String, "Dismissing")
        XCTAssertTrue(notificationButtons.element(boundBy: 1).isEnabled)
        attachScreenshot(named: "02-notification-dismissing", app: app)
        wait(for: [absence(of: app.staticTexts["First accumulated notice"])], timeout: 10)
        XCTAssertFalse(app.staticTexts["First accumulated notice"].exists)
        XCTAssertTrue(app.staticTexts["Second accumulated notice"].exists)
        XCTAssertTrue(app.staticTexts["2 unresolved items"].exists)
        XCTAssertTrue(app.menuBars.statusItems["opeco, 2 unresolved items"].waitForExistence(timeout: 5))
        attachScreenshot(named: "02-notification-dismissed", app: app)

        let requestDismiss = app.buttons["Dismiss Request"]
        requestDismiss.click()
        XCTAssertFalse(requestDismiss.isEnabled)
        XCTAssertEqual(requestDismiss.value as? String, "Dismissing")
        XCTAssertFalse(app.buttons["Yes"].isEnabled)
        attachScreenshot(named: "03-request-dismissing", app: app)
        wait(for: [absence(of: app.staticTexts["Continue the meeting?"])], timeout: 10)
        XCTAssertFalse(app.staticTexts["Continue the meeting?"].exists)
        XCTAssertTrue(app.staticTexts["Second accumulated notice"].exists)
        XCTAssertTrue(app.staticTexts["1 unresolved item"].exists)
        XCTAssertTrue(app.menuBars.statusItems["opeco, 1 unresolved item"].waitForExistence(timeout: 5))
        attachScreenshot(named: "03-request-dismissed", app: app)

        app.buttons["Dismiss Notification"].click()
        wait(for: [absence(of: app.staticTexts["Second accumulated notice"])], timeout: 10)
        XCTAssertFalse(app.staticTexts["Second accumulated notice"].exists)
        XCTAssertFalse(app.staticTexts["1 unresolved item"].exists)
        XCTAssertTrue(app.menuBars.statusItems["opeco, no unresolved items"].waitForExistence(timeout: 5))
        attachScreenshot(named: "04-all-cleared", app: app)
    }

    func testV4MessageAcceptsClipboardImage() {
        let fixture = NSImage(size: NSSize(width: 320, height: 180))
        fixture.lockFocus()
        NSColor.systemBlue.setFill()
        NSBezierPath(rect: NSRect(x: 0, y: 0, width: 320, height: 180)).fill()
        NSColor.white.setFill()
        NSBezierPath(ovalIn: NSRect(x: 120, y: 50, width: 80, height: 80)).fill()
        fixture.unlockFocus()
        NSPasteboard.general.clearContents()
        XCTAssertTrue(NSPasteboard.general.writeObjects([fixture]))

        let app = XCUIApplication()
        app.launchArguments = ["-ui-test-session-history", "-ui-test-photo-message"]
        app.launch()

        let statusItem = app.menuBars.statusItems["opeco, no unresolved items"]
        XCTAssertTrue(statusItem.waitForExistence(timeout: 5))
        statusItem.click()
        XCTAssertTrue(app.staticTexts["UI improvement test"].waitForExistence(timeout: 5))
        let compose = app.buttons["Send a Message"]
        XCTAssertTrue(compose.isHittable)
        compose.click()

        let message = app.textFields["mac-message-editor"]
        let send = app.buttons["Send"]
        XCTAssertTrue(message.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Paste Image"].exists)
        XCTAssertFalse(send.isEnabled)
        attachScreenshot(named: "30-message-empty-with-paste-image", app: app)

        message.click()
        app.typeKey("v", modifierFlags: .command)
        let preview = app.buttons["mac-selected-photo-preview"]
        XCTAssertTrue(preview.waitForExistence(timeout: 10))
        XCTAssertTrue(send.isEnabled)
        XCTAssertTrue(app.buttons["Remove photo 1"].exists)
        attachScreenshot(named: "31-clipboard-image-ready", app: app)

        app.buttons["Remove photo 1"].click()
        XCTAssertEqual(XCTWaiter().wait(for: [absence(of: preview)], timeout: 5), .completed)
        XCTAssertFalse(send.isEnabled)

        app.buttons["Paste Image"].click()
        XCTAssertTrue(preview.waitForExistence(timeout: 10))
        XCTAssertTrue(send.isEnabled)
        attachScreenshot(named: "32-paste-button-image-ready", app: app)

        app.buttons["Remove photo 1"].click()
        XCTAssertEqual(XCTWaiter().wait(for: [absence(of: preview)], timeout: 5), .completed)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString("ordinary text paste", forType: .string)
        message.click()
        app.typeKey("v", modifierFlags: .command)
        XCTAssertEqual(message.value as? String, "ordinary text paste")

        app.buttons["Cancel"].click()
        XCTAssertTrue(app.buttons["Send a Message"].waitForExistence(timeout: 5))
        attachScreenshot(named: "33-image-composer-cancelled", app: app)
    }

    func testSessionSyncErrorStaysOnTheCard() {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-test-session-history", "-ui-test-session-sync-error"]
        app.launch()

        let statusItem = app.menuBars.statusItems["opeco, 3 unresolved items"]
        XCTAssertTrue(statusItem.waitForExistence(timeout: 5))
        statusItem.click()
        XCTAssertTrue(app.staticTexts["UI improvement test"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Invalid server response: object fields do not match the protocol"].exists)
        XCTAssertFalse(app.staticTexts["error-message"].exists)
        attachScreenshot(named: "07-session-sync-error-on-card", app: app)
    }

    func testContextMenuAndLongPressToggleStatusAttention() {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-test-session-history"]
        app.launch()

        let statusItem = app.menuBars.statusItems["opeco, 3 unresolved items"]
        XCTAssertTrue(statusItem.waitForExistence(timeout: 5))
        statusItem.click()
        let opeco = app.images["session-opeco"]
        let watching = app.images["Watching Status Updates"]
        XCTAssertTrue(opeco.waitForExistence(timeout: 5))
        XCTAssertFalse(watching.exists)

        opeco.rightClick()
        let watch = app.menuItems["Watch Status Updates"]
        XCTAssertTrue(watch.waitForExistence(timeout: 5))
        watch.click()
        XCTAssertTrue(watching.waitForExistence(timeout: 5))
        attachScreenshot(named: "05-attention-on", app: app)

        opeco.press(forDuration: 1)
        let gone = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: watching)
        XCTAssertEqual(XCTWaiter().wait(for: [gone], timeout: 5), .completed)
        attachScreenshot(named: "06-attention-off", app: app)
    }

    func testDismissErrorKeepsRequestVisible() {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-test-session-history", "-ui-test-dismiss-error"]
        app.launch()

        let statusItem = app.menuBars.statusItems["opeco, 3 unresolved items"]
        XCTAssertTrue(statusItem.waitForExistence(timeout: 5))
        statusItem.click()

        XCTAssertTrue(app.staticTexts["Continue the meeting?"].waitForExistence(timeout: 5))
        app.buttons["Dismiss Request"].click()

        XCTAssertTrue(app.staticTexts["Continue the meeting?"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["error-message"].exists)
        XCTAssertTrue(app.staticTexts["3 unresolved items"].exists)
        attachScreenshot(named: "05-dismiss-error-keeps-request", app: app)
    }

    func testUnexpectedErrorResponseShowsItsStatusAndBody() {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-test-session-history", "-ui-test-unexpected-response"]
        app.launch()

        let statusItem = app.menuBars.statusItems["opeco, 3 unresolved items"]
        XCTAssertTrue(statusItem.waitForExistence(timeout: 5))
        statusItem.click()

        XCTAssertTrue(app.staticTexts["Continue the meeting?"].waitForExistence(timeout: 5))
        app.buttons["Dismiss Request"].click()

        let message = app.staticTexts["error-message"]
        XCTAssertTrue(message.waitForExistence(timeout: 5))
        XCTAssertEqual(message.value as? String, "Could not dismiss the request.\nopeco API: unexpected 500 response: \"error code: 1101\"")
        XCTAssertTrue(app.staticTexts["Continue the meeting?"].exists)
        attachScreenshot(named: "08-unexpected-error-response", app: app)
    }

    func testManagementWindowsOpenFromMenuBar() {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-test-session-history"]
        app.launch()

        let statusItem = app.menuBars.statusItems["opeco, 3 unresolved items"]
        XCTAssertTrue(statusItem.waitForExistence(timeout: 5))
        statusItem.click()

        app.buttons["Add Session"].click()
        XCTAssertTrue(app.staticTexts["Add Session"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Paste the one-shot link shown by opeco."].exists)
        XCTAssertTrue(app.textFields.firstMatch.exists)
        attachScreenshot(named: "05-add-session-window", app: app)

        app.typeKey("w", modifierFlags: .command)
        let deviceGroupButton = app.buttons["Manage group"]
        if !deviceGroupButton.exists {
            statusItem.click()
        }
        XCTAssertTrue(deviceGroupButton.waitForExistence(timeout: 5))
        deviceGroupButton.click()
        XCTAssertTrue(app.staticTexts["Device Group"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["ADD THIS MAC TO ANOTHER GROUP"].exists)
        XCTAssertTrue(app.staticTexts["GROUP DEVICES"].exists)
        XCTAssertTrue(app.staticTexts["This Mac"].exists)
        attachScreenshot(named: "06-device-group-window", app: app)
    }

    func testSettingsTurnOpenAtLoginOnAndOff() {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-test-session-history"]
        app.launch()

        let statusItem = app.menuBars.statusItems["opeco, 3 unresolved items"]
        XCTAssertTrue(statusItem.waitForExistence(timeout: 5))
        statusItem.click()
        XCTAssertTrue(app.buttons["Settings"].waitForExistence(timeout: 5))
        attachScreenshot(named: "10-menu-bar-settings-button", app: app)
        app.buttons["Settings"].click()
        let toggle = app.switches["open-at-login"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Quit"].isHittable)
        XCTAssertEqual(toggle.value as? Int, 0)
        attachScreenshot(named: "11-settings-open-at-login-off", app: app)

        toggle.click()
        XCTAssertEqual(toggle.value as? Int, 1)
        XCTAssertFalse(app.staticTexts["settings-error"].exists)
        reopenSettings(app, statusItem: statusItem, toggle: toggle)
        XCTAssertEqual(toggle.value as? Int, 1)
        attachScreenshot(named: "12-settings-open-at-login-on", app: app)

        toggle.click()
        XCTAssertEqual(toggle.value as? Int, 0)
        XCTAssertFalse(app.staticTexts["settings-error"].exists)
        reopenSettings(app, statusItem: statusItem, toggle: toggle)
        XCTAssertEqual(toggle.value as? Int, 0)
        attachScreenshot(named: "13-settings-open-at-login-off-again", app: app)
    }

    private func reopenSettings(_ app: XCUIApplication, statusItem: XCUIElement, toggle: XCUIElement) {
        app.typeKey("w", modifierFlags: .command)
        wait(for: [absence(of: toggle)], timeout: 5)
        statusItem.click()
        app.buttons["Settings"].click()
        XCTAssertTrue(toggle.waitForExistence(timeout: 5))
    }

    func testSessionsWidgetLinkOpensSessionsWindow() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-test-session-history"]
        app.launch()

        XCTAssertTrue(app.menuBars.statusItems["opeco, 3 unresolved items"].waitForExistence(timeout: 5))
        app.open(try XCTUnwrap(URL(string: "opecolink://sessions")))

        XCTAssertTrue(app.windows["Sessions"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.windows["Sessions"].staticTexts["UI improvement test"].exists)
        XCTAssertTrue(app.windows["Sessions"].staticTexts["Continue the meeting?"].exists)
        attachScreenshot(named: "07-widget-link-sessions-window", app: app)
        XCTAssertFalse(app.windows["Add Session"].exists)
    }

    func testSessionsWindowTilesCardsToFitItsWidth() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-test-session-history", "-ui-test-ipad-layout"]
        app.launch()

        XCTAssertTrue(app.menuBars.statusItems.firstMatch.waitForExistence(timeout: 5))
        app.open(try XCTUnwrap(URL(string: "opecolink://sessions")))
        let window = app.windows["Sessions"]
        XCTAssertTrue(window.waitForExistence(timeout: 5))
        let titles = ["Build pipeline", "Security audit", "UI improvement test"].map { window.staticTexts[$0] }
        XCTAssertTrue(titles[0].waitForExistence(timeout: 5))
        XCTAssertFalse(window.buttons["Quit"].exists)

        // CI runners have a 1024-point-wide screen, too narrow for three 340-point columns.
        resize(window, toWidth: 760)
        XCTAssertEqual(columnCount(of: titles), 2)
        attachScreenshot(named: "08-sessions-window-two-columns", element: window)

        resize(window, toWidth: 440)
        XCTAssertEqual(columnCount(of: titles), 1)
        attachScreenshot(named: "09-sessions-window-one-column", element: window)
    }

    func testDeviceAdditionRequiresConfirmationAndCanBeCancelled() {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-test-device-addition-approval"]
        app.launch()

        XCTAssertTrue(app.staticTexts["Add a Device?"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["The new device will receive notifications and can respond as a member of this device group."].exists)
        XCTAssertTrue(app.buttons["Add Device"].exists)
        attachScreenshot(named: "20-device-addition-confirmation", app: app)

        app.buttons["Cancel"].click()
        XCTAssertFalse(app.staticTexts["Add a Device?"].exists)
        attachScreenshot(named: "21-device-addition-cancelled", app: app)
    }

    func testDeviceAdditionFailureStaysVisible() {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-test-device-addition-approval", "-ui-test-device-addition-error"]
        app.launch()

        XCTAssertTrue(app.buttons["Add Device"].waitForExistence(timeout: 5))
        app.buttons["Add Device"].click()

        XCTAssertTrue(app.staticTexts["device-addition-error"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Add a Device?"].exists)
        attachScreenshot(named: "22-device-addition-error", app: app)
    }

    func testDeviceAdditionConfirmationCanProceed() {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-test-device-addition-approval"]
        app.launch()

        XCTAssertTrue(app.buttons["Add Device"].waitForExistence(timeout: 5))
        app.buttons["Add Device"].click()

        XCTAssertFalse(app.staticTexts["Add a Device?"].waitForExistence(timeout: 2))
        attachScreenshot(named: "23-device-addition-approved", app: app)
    }

    func testSessionLinkDoesNotRequestDeviceAdditionApproval() {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-test-session-link"]
        app.launch()

        let statusItem = app.menuBars.statusItems["opeco, 3 unresolved items"]
        XCTAssertTrue(statusItem.waitForExistence(timeout: 5))
        statusItem.click()
        app.buttons["Add Session"].click()

        let linkField = app.textFields.firstMatch
        XCTAssertTrue(linkField.waitForExistence(timeout: 5))
        linkField.click()
        NSPasteboard.general.clearContents()
        XCTAssertTrue(NSPasteboard.general.setString(sessionLinkFixture, forType: .string))
        linkField.typeKey("v", modifierFlags: .command)
        XCTAssertEqual(linkField.value as? String, sessionLinkFixture)
        app.buttons["Continue"].click()

        XCTAssertFalse(app.staticTexts["Add Session"].waitForExistence(timeout: 2))
        XCTAssertFalse(app.staticTexts["Add a Device?"].exists)
        app.menuBars.statusItems.firstMatch.click()
        attachScreenshot(named: "24-session-link-joined-without-device-approval", app: app)
        XCTAssertTrue(app.staticTexts["Session ui-test-"].waitForExistence(timeout: 5))
    }

    private var sessionLinkFixture: String {
        let secret = String(repeating: "A", count: 43)
        let publicKey = "BGsX0fLhLEJH-Lzm5WOkQPJ3A32BLeszoPShOUXYmMKWT-NC4v4af5uO5-tKfA-eFivOM1drMV7Oy7ZAaDe_UfU"
        return "https://opeco.link/join#v=4&s=ui-test-session01&p=ui-test-pairing01&t=\(secret)&a=\(secret)&k=\(publicKey)&c=aabbcc"
    }

    private func absence(of element: XCUIElement) -> XCTestExpectation {
        XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: element)
    }

    private func resize(_ window: XCUIElement, toWidth width: CGFloat) {
        let corner = window.coordinate(withNormalizedOffset: CGVector(dx: 1, dy: 1))
            .withOffset(CGVector(dx: -2, dy: -2))
        corner.press(forDuration: 0.2, thenDragTo: corner.withOffset(CGVector(dx: width - window.frame.width, dy: 0)))
        XCTAssertEqual(window.frame.width, width, accuracy: 4)
    }

    private func columnCount(of elements: [XCUIElement]) -> Int {
        Set(elements.map { Int($0.frame.minX.rounded()) }).count
    }

    private func attachScreenshot(named name: String, element: XCUIElement) {
        let attachment = XCTAttachment(screenshot: element.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func attachScreenshot(named name: String, app: XCUIApplication) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
