import XCTest
import CryptoKit

@MainActor
final class Phase08AppleUITests: MorrowUITestCase {
    private var app: XCUIApplication!
    private var directory: URL!

    override func setUp() async throws {
        try await super.setUp()
        directory = FileManager.default.temporaryDirectory.appendingPathComponent("clove-phase08-apple-" + UUID().uuidString)
        app = XCUIApplication()
    }

    override func tearDown() async throws {
        app.terminate()
        try? FileManager.default.removeItem(at: directory)
        let suffix = SHA256.hash(data: Data(directory.path.utf8)).map { String(format: "%02x", $0) }.joined()
        UserDefaults.standard.removePersistentDomain(forName: "com.karthiknadar.clove.test." + suffix)
        try await super.tearDown()
    }

    private func launch(_ extras: [String] = []) {
        app.launchArguments = ["--ui-testing", "--local-test-backend", "--license-unlocked-fixture", "--skip-onboarding",
                               "--data-directory", directory.path, "--appearance", "Light"] + extras
        app.launchAnchoredPopover(pinned: true)
        click("reminders.open")
        XCTAssertTrue(app.buttons["reminders.allow"].waitForExistence(timeout: 10))
        XCTAssertEqual(app.buttons["reminders.allow"].label, "Continue")
        XCTAssertFalse(app.buttons["shell.close"].exists)
        XCTAssertFalse(app.buttons["Back to meetings"].exists)
    }

    private func enterTitle(_ title: String) {
        let field = app.textFields["reminders.title"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.click(); field.typeKey("a", modifierFlags: .command)
        for character in title { field.typeKey(String(character), modifierFlags: []) }
    }

    private func click(_ identifier: String) {
        let button = app.buttons[identifier]
        XCTAssertTrue(button.waitForExistence(timeout: 8))
        if !button.isHittable { app.descendants(matching: .popover).firstMatch.scrollViews.firstMatch.swipeUp() }
        button.click()
    }

    private func capture(_ name: String) {
        let popover = app.descendants(matching: .popover).firstMatch
        XCTAssertTrue(popover.exists)
        XCTAssertLessThanOrEqual(popover.scrollViews.firstMatch.frame.width, 434)
        XCTAssertFalse(app.windows["window.editor"].exists)
        let attachment = XCTAttachment(screenshot: popover.screenshot())
        attachment.name = name; attachment.lifetime = .keepAlways; add(attachment)
    }

    func testRemindersReviewCreateCompleteUndoUseStableItemInPopover() {
        launch()
        capture("phase08-reminders-separate-permission")
        click("reminders.allow"); click("reminders.new")
        XCTAssertFalse(app.buttons["reminders.review"].isEnabled)
        enterTitle("TEST Prepare review")
        let due = app.descendants(matching: .any)["reminders.has-due"].firstMatch
        due.click()
        let time = app.textFields["reminders.due.time"]
        XCTAssertTrue(time.waitForExistence(timeout: 5))
        time.click()
        time.typeKey("a", modifierFlags: .command)
        for key in "174" { time.typeKey(String(key), modifierFlags: []) }
        XCTAssertFalse(app.buttons["reminders.review"].isEnabled)
        time.typeKey("5", modifierFlags: [])
        XCTAssertEqual(time.value as? String, "17:45")
        click("reminders.due.next-day")
        XCTAssertEqual(time.value as? String, "17:45")
        XCTAssertTrue(app.buttons["reminders.review"].isEnabled)
        capture("phase08-reminder-time")
        click("reminders.review")
        XCTAssertTrue(app.buttons["reminders.save"].waitForExistence(timeout: 5))
        let dueLabel = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'Due, '")).firstMatch
        XCTAssertTrue(dueLabel.label.contains("5:45") || dueLabel.label.contains("17:45"))
        click("Edit reminder")
        XCTAssertEqual(time.value as? String, "17:45")
        time.click()
        time.typeKey("a", modifierFlags: .command)
        for key in "10:15" { time.typeKey(String(key), modifierFlags: []) }
        click("reminders.review")
        XCTAssertTrue(dueLabel.label.contains("10:15"))
        XCTAssertFalse(app.buttons["Complete TEST Prepare review"].exists)
        capture("phase08-reminders-reviewed")
        click("reminders.save")
        let complete = app.buttons["Complete TEST Prepare review"]
        XCTAssertTrue(complete.waitForExistence(timeout: 8))
        XCTAssertTrue((complete.value as? String)?.contains("10:15") == true)
        let identity = complete.identifier
        XCTAssertTrue(identity.hasPrefix("reminders.complete."))
        complete.click()
        XCTAssertTrue(app.buttons["reminders.undo"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons[identity].exists)
        capture("phase08-reminders-completed")
        click("reminders.undo")
        XCTAssertTrue(app.buttons[identity].waitForExistence(timeout: 5))
        capture("phase08-reminders-undo-same-identity")
    }

    func testDeniedRemindersLeaveCalendarAgendaWorking() {
        launch(["--reminders-denied"])
        click("reminders.allow")
        XCTAssertTrue(app.buttons["reminders.settings"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["reminders.new"].exists)
        capture("phase08-reminders-denied")
        app.buttons["Back to meetings"].click()
        XCTAssertTrue(app.buttons["TEST Same title"].firstMatch.waitForExistence(timeout: 8))
        capture("phase08-calendar-after-reminders-denied")
    }

    func testRejectedReminderWriteKeepsEditableDraft() {
        launch(["--reminders-write-denied"])
        click("reminders.allow"); click("reminders.new")
        enterTitle("TEST Keep my draft")
        click("reminders.review"); click("reminders.save")
        XCTAssertTrue(app.descendants(matching: .any)["reminders.error"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Complete TEST Keep my draft"].exists)
        capture("phase08-reminder-write-rejected")
        app.buttons["Edit reminder"].click()
        XCTAssertEqual(app.textFields["reminders.title"].value as? String, "TEST Keep my draft")
    }

    func testRevokedRemindersHideActionsAndPreserveDraftAcrossRestart() {
        launch(["--reminders-revoked-on-save"])
        click("reminders.allow")
        click("reminders.new")
        enterTitle("TEST Resume after revocation")
        click("reminders.review")
        click("reminders.save")
        XCTAssertTrue(app.buttons["reminders.settings"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["reminders.save"].exists)
        XCTAssertFalse(app.buttons["Edit reminder"].exists)
        click("Back to meetings")
        XCTAssertTrue(app.buttons["TEST Same title"].firstMatch.waitForExistence(timeout: 8))

        app.terminate()
        launch()
        click("reminders.allow")
        click("reminders.new")
        XCTAssertTrue(app.textFields["reminders.title"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.textFields["reminders.title"].value as? String, "TEST Resume after revocation")
        click("reminders.review")
        click("reminders.save")
        XCTAssertTrue(app.buttons["Complete TEST Resume after revocation"].waitForExistence(timeout: 8))
    }

    func testEventStoreChangeRemovesRemindersFromOpenPopoverAfterRevocation() {
        launch(["--reminders-revoked-after-completion"])
        click("reminders.allow")
        for title in ["TEST Remaining item", "TEST Completed item"] {
            click("reminders.new")
            enterTitle(title)
            click("reminders.review")
            click("reminders.save")
            XCTAssertTrue(app.buttons["Complete " + title].waitForExistence(timeout: 8))
        }
        click("Complete TEST Completed item")
        XCTAssertTrue(app.buttons["reminders.settings"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Complete TEST Remaining item"].exists)
        XCTAssertFalse(app.buttons["reminders.undo"].exists)
        XCTAssertFalse(app.buttons["reminders.new"].exists)
    }
}
