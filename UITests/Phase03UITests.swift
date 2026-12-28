import XCTest

@MainActor
final class Phase03UITests: MorrowUITestCase {
    private func launch(_ extras: [String] = [], controlled: Bool = true) -> (XCUIApplication, URL) {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("clove-phase03-ui-" + UUID().uuidString)
        let app = XCUIApplication()
        app.launchArguments = ["--license-unlocked-fixture", "--ui-testing", "--local-test-backend", "--calendar-denied", "--data-directory", directory.path,
                               "--appearance", "Light", "--provider-accounts", "--skip-onboarding"] + (controlled ? ["--provider-test-backend"] : []) + extras
        app.launch(); app.openMorrowPopover()
        return (app, directory)
    }
    private func clean(_ app: XCUIApplication, _ directory: URL) { app.terminate(); try? FileManager.default.removeItem(at: directory) }
    private func capture(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.descendants(matching: .popover).firstMatch.screenshot())
        attachment.name = name; attachment.lifetime = .keepAlways; add(attachment)
    }
    private func addConnection(_ app: XCUIApplication) {
        XCTAssertTrue(app.buttons["provider.add"].waitForExistence(timeout: 8)); app.buttons["provider.add"].click()
        XCTAssertTrue(app.buttons["provider.connect-google"].waitForExistence(timeout: 5))
        app.buttons["provider.connect-google"].click()
    }

    func testCompactConnectionsSelectionAndIsolatedDisconnect() {
        let (app, data) = launch(); defer { clean(app, data) }
        XCTAssertTrue(app.buttons["provider.add"].waitForExistence(timeout: 8))
        capture(app, "phase03-accounts-empty")
        app.buttons["provider.add"].click()
        let disclosure = NSPredicate(format: "value CONTAINS %@ AND value CONTAINS %@", "All readable calendars start selected", "keeps local copies")
        XCTAssertTrue(app.staticTexts.matching(disclosure).firstMatch.waitForExistence(timeout: 5))
        capture(app, "phase03-provider-picker")
        app.buttons["provider.connect-google"].click()
        XCTAssertTrue(app.buttons["provider.disconnect.one@example.test"].waitForExistence(timeout: 8))
        XCTAssertFalse(app.windows["window.editor"].exists)
        addConnection(app)
        XCTAssertTrue(app.buttons["provider.disconnect.two@example.test"].waitForExistence(timeout: 8))
        capture(app, "phase03-two-accounts")
        let calendarDisclosure = app.buttons["provider.calendars-toggle.one@example.test"]
        XCTAssertTrue(calendarDisclosure.waitForExistence(timeout: 3)); calendarDisclosure.click()
        let debug = XCTAttachment(string: app.debugDescription); debug.name = "phase03-expanded-calendars-tree"; debug.lifetime = .keepAlways; add(debug)
        capture(app, "phase03-expanded-calendars")
        let calendar = app.checkBoxes["provider.calendar.one@example.test.primary"]
        XCTAssertTrue(calendar.waitForExistence(timeout: 3)); calendar.click()
        app.buttons["provider.disconnect.one@example.test"].click()
        XCTAssertTrue(app.buttons["provider.disconnect-local"].waitForExistence(timeout: 5))
        capture(app, "phase03-disconnect")
        app.buttons["provider.disconnect-local"].click()
        XCTAssertTrue(app.buttons["provider.disconnect.two@example.test"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.staticTexts["provider.health.one@example.test"].exists)
        XCTAssertEqual(app.staticTexts["provider.health.one@example.test"].value as? String, "Disconnected · information kept")
        XCTAssertEqual(app.staticTexts["provider.health.two@example.test"].value as? String, "Connected · read-only Calendar")
    }

    func testCancelAuthorizationKeepsEmptyAccountsAndStaysInPopover() {
        let (app, data) = launch(["--provider-waits"]); defer { clean(app, data) }
        addConnection(app)
        XCTAssertTrue(app.buttons["provider.auth-action"].waitForExistence(timeout: 5))
        capture(app, "phase03-auth")
        app.buttons["provider.auth-action"].click()
        XCTAssertTrue(app.buttons["provider.add"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["provider.disconnect.one@example.test"].exists)
        XCTAssertFalse(app.windows["window.editor"].exists)
    }

    func testDeclinedConsentShowsRecoverableError() {
        let (app, data) = launch(["--provider-denied"]); defer { clean(app, data) }
        addConnection(app)
        let message = app.staticTexts.matching(NSPredicate(format: "value CONTAINS %@", "access was declined")).firstMatch
        XCTAssertTrue(message.waitForExistence(timeout: 8))
        XCTAssertTrue(app.buttons["provider.auth-action"].isEnabled)
    }

    func testWrongAccountReconnectPreservesOriginalConnection() {
        let (app, data) = launch(); defer { clean(app, data) }
        addConnection(app)
        XCTAssertTrue(app.buttons["provider.reconnect.one@example.test"].waitForExistence(timeout: 8))
        app.buttons["provider.reconnect.one@example.test"].click()
        XCTAssertTrue(app.buttons["provider.reconnect-confirm"].waitForExistence(timeout: 5))
        capture(app, "phase03-reconnect")
        app.buttons["provider.reconnect-confirm"].click()
        let message = app.staticTexts.matching(NSPredicate(format: "value CONTAINS %@", "different Google account")).firstMatch
        XCTAssertTrue(message.waitForExistence(timeout: 8))
        app.buttons["provider.back"].click()
        app.buttons["shell.settings"].click()
        app.buttons["settings.providers"].click()
        XCTAssertTrue(app.buttons["provider.disconnect.one@example.test"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["provider.disconnect.two@example.test"].exists)
    }

    func testMissingDevelopmentClientDoesNotPretendToConnect() {
        let (app, data) = launch(controlled: false); defer { clean(app, data) }
        XCTAssertTrue(app.buttons["provider.add"].waitForExistence(timeout: 8)); app.buttons["provider.add"].click()
        XCTAssertTrue(app.buttons["provider.import"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["provider.connect-google"].isEnabled)
        XCTAssertFalse(app.buttons["provider.disconnect.one@example.test"].exists)
        capture(app, "phase03-client-setup")
    }
}
