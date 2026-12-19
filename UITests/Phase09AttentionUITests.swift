import AppKit
import CryptoKit
import XCTest

@MainActor
final class Phase09AttentionUITests: MorrowUITestCase {
    private var app: XCUIApplication!
    private var directory: URL!

    override func setUp() async throws {
        try await super.setUp()
        directory = FileManager.default.temporaryDirectory.appendingPathComponent("clove-phase09-ui-" + UUID().uuidString)
        app = XCUIApplication()
    }

    override func tearDown() async throws {
        app.terminate()
        try? FileManager.default.removeItem(at: directory)
        let suffix = SHA256.hash(data: Data(directory.path.utf8)).map { String(format: "%02x", $0) }.joined()
        UserDefaults.standard.removePersistentDomain(forName: "com.karthiknadar.clove.test." + suffix)
        try await super.tearDown()
    }

    private func launch(_ entry: String, ready: String, extras: [String] = []) {
        app.launchArguments = ["--ui-testing", "--phase09-test-backend", "--license-unlocked-fixture", "--local-test-backend",
                               "--skip-onboarding", "--data-directory", directory.path, "--appearance", "Light",
                               "-attention.statusMode", "iconOnly",
                               "--attention-report", directory.appendingPathComponent("attention-ui-report.json").path,
                               entry] + extras
        app.launch()
        if entry == "--attention-settings" {
            app.activate()
        } else if !element(ready).exists {
            app.menuBars.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.75, dy: 0)).hover()
            let status = element("morrow.status")
            if status.waitForExistence(timeout: 5) { status.hover() }
        }
        XCTAssertTrue(element(ready).waitForExistence(timeout: 10), "Waiting for \(ready)")
    }

    private func element(_ identifier: String) -> XCUIElement { app.descendants(matching: .any)[identifier].firstMatch }

    private func reveal(_ target: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(target.waitForExistence(timeout: 8), file: file, line: line)
        for _ in 0..<10 {
            if target.isHittable { return }
            let popover = app.descendants(matching: .popover).firstMatch
            let scroll = popover.exists ? popover.scrollViews.firstMatch : app.windows["window.settings"].scrollViews["settings.detail"]
            XCTAssertTrue(scroll.exists, file: file, line: line)
            scroll.swipeUp()
        }
        XCTAssertTrue(target.isHittable, file: file, line: line)
    }

    private func click(_ identifier: String, file: StaticString = #filePath, line: UInt = #line) {
        let target = element(identifier)
        reveal(target, file: file, line: line)
        XCTAssertTrue(target.isEnabled, file: file, line: line)
        target.click()
    }

    private func choose(_ value: String, from identifier: String) {
        let picker = app.buttons[identifier]
        reveal(picker); picker.click()
        let item = app.buttons[value]
        XCTAssertTrue(item.waitForExistence(timeout: 5)); item.click()
    }

    private func assertOn(_ identifier: String, _ expected: Bool, file: StaticString = #filePath, line: UInt = #line) {
        let value = element(identifier).value
        let selected = (value as? Int) == 1 || (value as? String) == "1"
        XCTAssertEqual(selected, expected, file: file, line: line)
    }

    private func waitReport(_ key: String, equals value: Int, file: StaticString = #filePath, line: UInt = #line) {
        let reportFile = directory.appendingPathComponent("attention-ui-report.json")
        let expectation = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            guard let data = try? Data(contentsOf: reportFile),
                  let report = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return false }
            return (report[key] as? NSNumber)?.intValue == value
        }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [expectation], timeout: 10), .completed, "Expected \(key)=\(value)", file: file, line: line)
    }

    private func capturePopover(_ name: String) {
        let popover = app.descendants(matching: .popover).firstMatch
        XCTAssertTrue(popover.exists)
        XCTAssertLessThanOrEqual(popover.scrollViews.firstMatch.frame.width, 434)
        XCTAssertFalse(app.windows["window.editor"].exists)
        let attachment = XCTAttachment(screenshot: popover.screenshot())
        attachment.name = name; attachment.lifetime = .keepAlways; add(attachment)
    }

    private func assertPrivateContent(in target: XCUIElement? = nil) {
        let scope = target ?? app!
        XCTAssertFalse(scope.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "Design review")).firstMatch.exists)
        XCTAssertFalse(scope.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "Test work calendar")).firstMatch.exists)
        XCTAssertTrue(scope.staticTexts["Your meeting is about to start."].exists)
    }

    func testPreferencesRequireOptInAndPersistAcrossRestart() {
        launch("--attention-settings", ready: "attention.system-enabled")
        assertOn("attention.system-enabled", false)
        assertOn("attention.full-screen-enabled", false)
        assertOn("attention.sound", false)
        assertOn("attention.pause", false)
        waitReport("notification_permission_requests", equals: 0)
        choose("10 minutes", from: "attention.lead-minutes")
        choose("5 minutes", from: "attention.snooze-minutes")
        click("attention.system-enabled"); click("attention.full-screen-enabled"); click("attention.sound"); click("attention.pause")
        waitReport("notification_permission_requests", equals: 1)
        waitReport("lead_minutes", equals: 10)
        waitReport("snooze_minutes", equals: 5)
        app.terminate()
        launch("--attention-settings", ready: "attention.system-enabled")
        assertOn("attention.system-enabled", true)
        assertOn("attention.full-screen-enabled", true)
        assertOn("attention.sound", true)
        assertOn("attention.pause", true)
        XCTAssertEqual(app.buttons["attention.lead-minutes"].value as? String, "10 minutes")
        XCTAssertEqual(app.buttons["attention.snooze-minutes"].value as? String, "5 minutes")
    }

    func testPrivateSmallAlertHidesTitleAndCalendarWithoutRemovingManualActions() {
        launch("--attention-private", ready: "attention.join")
        assertPrivateContent()
        XCTAssertTrue(element("attention.join").isEnabled)
        XCTAssertTrue(element("attention.snooze").isEnabled)
        XCTAssertTrue(element("attention.details").exists)
        capturePopover("phase09-private-small-alert")
        click("attention.dismiss")
        waitReport("dismissed_count", equals: 1)
    }

    func testSnoozeAndMutePersistOccurrenceChoices() {
        launch("--attention-reminder", ready: "attention.snooze")
        click("attention.snooze")
        waitReport("snoozed_count", equals: 1)
        app.terminate()
        launch("--attention-reminder", ready: "attention.mute")
        click("attention.mute")
        waitReport("muted_count", equals: 1)
        waitReport("browser_open_count", equals: 0)
    }

    func testAutomaticOpeningRequiresAnExplicitCalendarConfirmation() {
        launch("--attention-auto-open", ready: "attention.confirm-auto-open")
        XCTAssertTrue(app.staticTexts["Test work calendar"].exists)
        waitReport("auto_open_calendar_count", equals: 0)
        capturePopover("phase09-auto-open-explicit-consent")
        click("attention.keep-manual")
        waitReport("auto_open_calendar_count", equals: 0)
        waitReport("browser_open_count", equals: 0)
        app.terminate()
        launch("--attention-auto-open", ready: "attention.confirm-auto-open")
        click("attention.confirm-auto-open")
        waitReport("auto_open_calendar_count", equals: 1)
        app.terminate()
        launch("--attention-settings", ready: "attention.disable-auto-open")
        click("attention.disable-auto-open")
        waitReport("auto_open_calendar_count", equals: 0)
    }

    func testFullScreenPreviewRespectsPrivacyAndEscapeDismisses() {
        launch("--attention-settings", ready: "attention.system-enabled", extras: ["--large-text"])
        app.buttons["Appearance"].click()
        click("settings.private-titles")
        app.buttons["Reminders"].click()
        click("attention.preview-full")
        let fullScreen = app.windows["morrow.attention.full-screen"]
        XCTAssertTrue(fullScreen.waitForExistence(timeout: 8))
        assertPrivateContent(in: fullScreen)
        XCTAssertTrue(element("attention.full-join").isEnabled)
        XCTAssertTrue(element("attention.full-dismiss").isHittable)
        let attachment = XCTAttachment(screenshot: fullScreen.screenshot())
        attachment.name = "phase09-full-screen-private-large-text"; attachment.lifetime = .keepAlways; add(attachment)
        app.typeKey(.escape, modifierFlags: [])
        let closed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == NO"), object: fullScreen)
        XCTAssertEqual(XCTWaiter.wait(for: [closed], timeout: 5), .completed)
    }

    func testDeniedSystemNotificationsKeepManualJoinAvailable() {
        launch("--attention-settings", ready: "attention.system-enabled", extras: ["--attention-denied"])
        click("attention.system-enabled")
        XCTAssertTrue(element("attention.open-notification-settings").waitForExistence(timeout: 8))
        capturePopover("phase09-denied-notification-repair")
        app.terminate()
        launch("--attention-reminder", ready: "attention.join", extras: ["--attention-denied"])
        XCTAssertTrue(element("attention.join").isEnabled)
        click("attention.join")
        waitReport("browser_open_count", equals: 1)
    }

    func testOngoingBlockUsesScheduledIntervalAndOffersRejoin() {
        launch("--attention-active", ready: "attention.rejoin")
        let remaining = element("attention.active-time-left")
        let text = remaining.label + " " + (remaining.value as? String ?? "")
        XCTAssertTrue(text.contains("SCHEDULED NOW"), text)
        XCTAssertTrue(text.contains("25 MINUTES LEFT"), text)
        XCTAssertTrue(element("attention.rejoin").isEnabled)
        XCTAssertTrue(element("attention.copy-link").isEnabled)
        capturePopover("phase09-scheduled-ongoing")
    }
}
