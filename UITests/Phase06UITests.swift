import XCTest
import AppKit
import CryptoKit

@MainActor
final class Phase06UITests: MorrowUITestCase {
    private var app: XCUIApplication!
    private var directory: URL!
    override func setUp() async throws {
        try await super.setUp()
        directory = FileManager.default.temporaryDirectory.appendingPathComponent("clove-phase06-ui-"+UUID().uuidString)
        app = XCUIApplication()
    }
    private func launchPopover(_ extras: [String], pinned: Bool) {
        app.launchArguments = ["--ui-testing", "--google-test-backend", "--license-unlocked-fixture", "--local-test-backend",
                               "--calendar-denied", "--skip-onboarding", "--data-directory", directory.path,
                               "-attention.statusMode", "iconOnly", "--appearance", "Light"] + extras
        app.launchAnchoredPopover(pinned: pinned)
    }
    private func launch(_ extras:[String] = []) {
        launchPopover(extras, pinned: true)
        let start = app.buttons["google.start"]
        XCTAssertTrue(start.waitForExistence(timeout: 8))
        start.click()
    }
    override func tearDown() async throws {
        app.terminate(); try? FileManager.default.removeItem(at:directory)
        let suffix = SHA256.hash(data:Data(directory.path.utf8)).map { String(format:"%02x",$0) }.joined()
        UserDefaults.standard.removePersistentDomain(forName:"com.karthiknadar.clove.test."+suffix)
        try await super.tearDown()
    }
    private var popover: XCUIElement { app.descendants(matching:.popover).firstMatch }
    private func enter(_ value:String, _ element:XCUIElement) {
        XCTAssertTrue(element.waitForExistence(timeout:8)); element.click(); element.typeKey("a",modifierFlags:.command)
        for character in value { element.typeKey(String(character),modifierFlags:[]) }
    }
    private func capture(_ name:String) {
        XCTAssertTrue(popover.exists); XCTAssertLessThanOrEqual(popover.scrollViews.firstMatch.frame.width,434)
        let attachment = XCTAttachment(screenshot:popover.screenshot()); attachment.name = name; attachment.lifetime = .keepAlways; add(attachment)
    }
    func testInstantMeetCopyAndExplicitSaveRoomStayInPopover() throws {
        launch()
        XCTAssertTrue(app.buttons["google.create-meet"].waitForExistence(timeout:12)); capture("phase06-instant")
        app.buttons["google.create-meet"].click()
        XCTAssertTrue(app.buttons["google.copy"].waitForExistence(timeout:8)); capture("phase06-created")
        XCTAssertFalse(app.windows["window.editor"].exists)
        try verifyCopy({ app.buttons["google.copy"].click() }) { $0 == "https://meet.google.com/abc-defg-hij" }
        app.buttons["google.save-room"].click()
        XCTAssertTrue(app.textFields["room.name"].waitForExistence(timeout:5)); enter("TEST Saved Google room",app.textFields["room.name"])
        app.buttons["room.save"].click()
        XCTAssertTrue(app.buttons["TEST Saved Google room"].waitForExistence(timeout:5)); capture("phase06-saved-room")
    }
    func testDirectGoogleAgendaWorksWithAppleCalendarPermissionDenied() {
        launch()
        XCTAssertTrue(app.buttons["google.create-meet"].waitForExistence(timeout:12))
        app.buttons["Back to meetings"].click()
        XCTAssertTrue(app.buttons["TEST Google standup"].waitForExistence(timeout:8))
        XCTAssertTrue(app.buttons["TEST Google second account"].exists)
        capture("phase06-google-agenda")
    }
    func testOptionalMeetConsentPreservesReadConnectionAndReturnsToCreation() {
        launch(["--google-fixture-readonly"])
        XCTAssertTrue(app.buttons["google.enable-meet"].waitForExistence(timeout:12)); app.buttons["google.enable-meet"].click()
        XCTAssertTrue(app.buttons["provider.reconnect-confirm"].waitForExistence(timeout:5)); capture("phase06-capability")
        app.buttons["provider.reconnect-confirm"].click()
        XCTAssertTrue(app.buttons["google.create-meet"].waitForExistence(timeout:8))
        app.buttons["google.create-meet"].click()
        XCTAssertTrue(app.buttons["google.copy"].waitForExistence(timeout:8))
    }

    private func tap(_ id: String, file: StaticString = #filePath, line: UInt = #line) {
        let button = app.buttons[id]
        XCTAssertTrue(button.waitForExistence(timeout: 10), file: file, line: line)
        button.click()
    }

    func testCalendarConsentReturnsToQuickAddDraftOnChosenAccount() {
        launchPopover(["--google-fixture-readonly"], pinned: false)
        tap("schedule.quick-add")
        enter("Planning tomorrow at 13:45 for 45m", app.textFields["schedule.quick-text"])
        tap("schedule.parse-quick-add")
        tap("schedule.enable-edit.two@example.test")
        tap("provider.reconnect-confirm")
        let title = app.textFields["schedule.title"]
        XCTAssertTrue(title.waitForExistence(timeout: 10))
        XCTAssertEqual(title.value as? String, "Planning")
        XCTAssertEqual(app.textFields["schedule.time"].value as? String, "13:45")
        XCTAssertEqual(app.textFields["schedule.end-time"].value as? String, "14:30")
        XCTAssertEqual(app.buttons["schedule.calendar"].value as? String, "Test calendar · two@example.test")
        XCTAssertTrue(app.buttons["schedule.review"].isEnabled)
        XCTAssertFalse(app.windows["window.editor"].exists)
        enableFirstCalendarInSettings()
        tap("schedule.begin")
        XCTAssertTrue(title.waitForExistence(timeout: 10))
        XCTAssertEqual(title.value as? String, "Planning")
        XCTAssertEqual(app.buttons["schedule.calendar"].value as? String, "Test calendar · two@example.test")
    }

    func testDeclinedEditingRetainsReadAndMeetAccess() {
        launch(["--google-fixture-readonly", "--google-partial-edit-grant"])
        tap("google.enable-meet")
        tap("provider.reconnect-confirm")
        XCTAssertTrue(app.buttons["google.create-meet"].waitForExistence(timeout: 10))
        tap("google.compose-event")
        tap("schedule.enable-edit.one@example.test")
        tap("provider.reconnect-confirm")
        let denial = app.staticTexts.matching(NSPredicate(format: "value CONTAINS %@", "did not allow this capability")).firstMatch
        XCTAssertTrue(denial.waitForExistence(timeout: 10))
        tap("provider.back")
        XCTAssertTrue(app.buttons["schedule.enable-edit.one@example.test"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.textFields["schedule.title"].exists)
        tap("Back to meetings")
        XCTAssertTrue(app.buttons["TEST Google standup"].waitForExistence(timeout: 8))
        tap("google.start")
        XCTAssertTrue(app.buttons["google.create-meet"].waitForExistence(timeout: 5))
    }

    func testCancelCalendarConsentReturnsToSchedule() {
        launchPopover(["--google-fixture-readonly", "--google-edit-waits"], pinned: false)
        tap("schedule.begin")
        tap("schedule.enable-edit.one@example.test")
        tap("provider.reconnect-confirm")
        tap("provider.auth-action")
        XCTAssertTrue(app.buttons["schedule.enable-edit.one@example.test"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["schedule.enable-edit.two@example.test"].exists)
        XCTAssertFalse(app.textFields["schedule.title"].exists)
        XCTAssertFalse(app.buttons["provider.add"].exists)
    }

    private func enableFirstCalendarInSettings() {
        tap("shell.settings")
        tap("settings.nav.accounts")
        tap("provider.enable-edit.one@example.test")
        tap("provider.reconnect-confirm")
        let settings = app.windows["window.settings"]
        let first = settings.staticTexts["provider.health.one@example.test"]
        let edited = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value CONTAINS %@", "Owned events"), object: first)
        XCTAssertEqual(XCTWaiter.wait(for: [edited], timeout: 10), .completed)
        XCTAssertFalse(settings.buttons["provider.enable-edit.one@example.test"].exists)
        let settled = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == NO"), object: app.buttons["provider.auth-action"])
        XCTAssertEqual(XCTWaiter.wait(for: [settled], timeout: 10), .completed)
        app.openMorrowPopover()
    }

    func testSettingsEditingUnlocksCachedEventWithoutRestart() throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let start = try XCTUnwrap(Calendar.current.date(bySettingHour: 12, minute: 0, second: 0, of: .now))
        let zone = TimeZone.current.identifier
        let record: [String: Any] = [
            "id": "owned1", "iCalUID": "owned1@example.test", "etag": "v1", "status": "confirmed",
            "summary": "TEST Existing event", "organizer": ["self": true],
            "start": ["dateTime": start.ISO8601Format(), "timeZone": zone],
            "end": ["dateTime": start.addingTimeInterval(1800).ISO8601Format(), "timeZone": zone]
        ]
        let data = try JSONSerialization.data(withJSONObject: ["records": ["one/owned1": record], "version": 1])
        try data.write(to: directory.appendingPathComponent("controlled-google-events.json"))
        launchPopover(["--google-fixture-readonly"], pinned: false)
        tap("TEST Existing event")
        XCTAssertTrue(app.buttons["Back to meetings"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["schedule.edit"].exists)
        enableFirstCalendarInSettings()
        tap("TEST Existing event")
        tap("schedule.edit")
        let title = app.textFields["schedule.title"]
        XCTAssertTrue(title.waitForExistence(timeout: 8))
        XCTAssertEqual(title.value as? String, "TEST Existing event")
        XCTAssertEqual(app.buttons["schedule.calendar"].value as? String, "Test calendar · one@example.test")
        XCTAssertTrue(app.buttons["schedule.review"].isEnabled)
    }

    func testSettingsEnablesEditingAndMeetOnlyForChosenAccount() {
        launchPopover(["--google-fixture-readonly"], pinned: false)
        enableFirstCalendarInSettings()
        tap("schedule.quick-add")
        enter("Planning tomorrow at 13:45 for 45m", app.textFields["schedule.quick-text"])
        tap("schedule.parse-quick-add")
        XCTAssertTrue(app.textFields["schedule.title"].waitForExistence(timeout: 10))
        XCTAssertEqual(app.buttons["schedule.calendar"].value as? String, "Test calendar · one@example.test")
        XCTAssertTrue(app.buttons["schedule.review"].isEnabled)
        tap("shell.settings")
        tap("settings.nav.accounts")
        tap("provider.enable-meet.one@example.test")
        tap("provider.reconnect-confirm")
        let settings = app.windows["window.settings"]
        let first = settings.staticTexts["provider.health.one@example.test"]
        let both = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", "Connected · Calendar · Meet · Owned events"), object: first)
        XCTAssertEqual(XCTWaiter.wait(for: [both], timeout: 10), .completed)
        XCTAssertEqual(settings.staticTexts["provider.health.two@example.test"].value as? String, "Connected · read-only Calendar")
        XCTAssertTrue(settings.buttons["provider.enable-edit.two@example.test"].exists)
    }
    func testUnknownInstantResultDoesNotOfferBlindRetry() {
        launch(["--google-meet-timeout"])
        XCTAssertTrue(app.buttons["google.create-meet"].waitForExistence(timeout:12)); app.buttons["google.create-meet"].click()
        XCTAssertTrue(app.buttons["google.separate"].waitForExistence(timeout:8)); XCTAssertFalse(app.buttons["google.separate"].isEnabled)
        XCTAssertFalse(app.buttons["google.retry-event"].exists)
        capture("phase06-unknown-meet")
        app.buttons["Back to meetings"].click(); app.buttons["google.start"].click()
        XCTAssertTrue(app.buttons["google.separate"].exists)
    }
    func testWriteDenialKeepsConnectionAndOffersTheDraft() {
        launch(["--google-write-denied"])
        XCTAssertTrue(app.buttons["google.create-meet"].waitForExistence(timeout:12)); app.buttons["google.create-meet"].click()
        XCTAssertTrue(app.buttons["google.back-draft"].waitForExistence(timeout:8)); capture("phase06-permission-error")
        app.buttons["google.back-draft"].click()
        XCTAssertTrue(app.buttons["google.create-meet"].exists)
    }
}
