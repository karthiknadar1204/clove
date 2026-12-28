import AppKit
import CryptoKit
import XCTest

@MainActor
final class Phase08SchedulingUITests: MorrowUITestCase {
    private var app: XCUIApplication!
    private var directory: URL!

    override func setUp() async throws {
        try await super.setUp()
        directory = FileManager.default.temporaryDirectory.appendingPathComponent("clove-phase08-scheduling-" + UUID().uuidString)
        app = XCUIApplication()
    }

    override func tearDown() async throws {
        app.terminate()
        try? FileManager.default.removeItem(at: directory)
        let suffix = SHA256.hash(data: Data(directory.path.utf8)).map { String(format: "%02x", $0) }.joined()
        UserDefaults.standard.removePersistentDomain(forName: "com.karthiknadar.clove.test." + suffix)
        try await super.tearDown()
    }

    private func launch(_ extras: [String] = [], entry: String = "--schedule", ready: String = "schedule.title") {
        app.launchArguments = ["--ui-testing", "--google-test-backend", "--license-unlocked-fixture", "--local-test-backend",
                               "--calendar-denied", "--skip-onboarding", "--data-directory", directory.path,
                               "-attention.statusMode", "iconOnly", "--appearance", "Light"] + extras
        app.launchAnchoredPopover(pinned: true)
        tap(entry == "--quick-add" ? "schedule.quick-add" : "schedule.begin")
        XCTAssertTrue(element(ready).waitForExistence(timeout: 15))
    }

    private var popover: XCUIElement { app.descendants(matching: .popover).firstMatch }
    private func element(_ identifier: String) -> XCUIElement { app.descendants(matching: .any)[identifier].firstMatch }

    private func reveal(_ target: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(target.exists || target.waitForExistence(timeout: 10), file: file, line: line)
        let scroll = popover.scrollViews.firstMatch
        for _ in 0..<8 {
            if target.isHittable { return }
            if !target.frame.isEmpty && target.frame.midY < scroll.frame.midY {
                scroll.swipeDown()
            } else {
                scroll.swipeUp()
            }
        }
        XCTAssertTrue(target.isHittable, file: file, line: line)
    }

    private func tap(_ identifier: String, file: StaticString = #filePath, line: UInt = #line) {
        if identifier == "schedule.saved-details" {
            let settled = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == NO"), object: element("schedule.busy"))
            XCTAssertEqual(XCTWaiter.wait(for: [settled], timeout: 10), .completed, file: file, line: line)
        }
        let button = app.buttons[identifier]
        let target = button.exists ? button : element(identifier)
        reveal(target, file: file, line: line)
        XCTAssertTrue(target.isEnabled, file: file, line: line)
        target.click()
    }

    private func enter(_ value: String, into identifier: String) {
        let field = element(identifier)
        reveal(field)
        field.click(); field.typeKey("a", modifierFlags: .command)
        if value.isEmpty { field.typeKey(.delete, modifierFlags: []) }
        for character in value { field.typeKey(String(character), modifierFlags: []) }
        XCTAssertEqual(field.value as? String, value)
    }

    private func choose(_ value: String, from identifier: String) {
        let picker = app.buttons[identifier]
        reveal(picker); picker.click()
        if app.textFields["picker.search"].exists {
            for character in value { app.typeKey(String(character), modifierFlags: []) }
        }
        let item = app.buttons[value]
        XCTAssertTrue(item.exists || item.waitForExistence(timeout: 5)); item.click()
    }

    private func expandOptions() {
        tap("schedule.more-options")
        XCTAssertTrue(app.textFields["schedule.location"].waitForExistence(timeout: 5))
    }

    private func capture(_ name: String) {
        XCTAssertTrue(popover.exists)
        XCTAssertLessThanOrEqual(popover.scrollViews.firstMatch.frame.width, 434)
        XCTAssertFalse(app.windows["window.editor"].exists)
        let attachment = XCTAttachment(screenshot: popover.screenshot())
        attachment.name = name; attachment.lifetime = .keepAlways; add(attachment)
    }

    private func providerEvents() -> [[String: Any]] {
        let file = directory.appendingPathComponent("controlled-google-events.json")
        guard FileManager.default.fileExists(atPath: file.path) else { return [] }
        guard let data = try? Data(contentsOf: file),
              let state = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let records = state["records"] as? [String: [String: Any]] else {
            XCTFail("The controlled provider's saved event report is unreadable.")
            return []
        }
        return Array(records.values)
    }

    private func prepareNearTermDraft(_ title: String) {
        let start = Date().addingTimeInterval(300)
        let calendar = Calendar.current
        let day = calendar.isDateInToday(start) ? "today" : "tomorrow"
        let formatter = DateFormatter(); formatter.dateFormat = "HH:mm"
        enter(title + " " + day + " at " + formatter.string(from: start) + " for 45m", into: "schedule.quick-text")
        tap("schedule.parse-quick-add")
        XCTAssertTrue(app.textFields["schedule.title"].waitForExistence(timeout: 10))
        XCTAssertEqual(app.textFields["schedule.title"].value as? String, title)
    }

    private func review(_ expectsOverlap: Bool = false) {
        tap("schedule.review")
        if expectsOverlap {
            XCTAssertTrue(app.buttons["schedule.override-conflicts"].waitForExistence(timeout: 10))
            XCTAssertTrue(app.staticTexts["Observed overlaps"].exists)
        }
        if app.buttons["schedule.override-conflicts"].waitForExistence(timeout: expectsOverlap ? 1 : 3) {
            XCTAssertFalse(app.buttons["schedule.save"].exists)
            tap("schedule.override-conflicts")
        }
        XCTAssertTrue(app.buttons["schedule.save"].waitForExistence(timeout: 10))
    }

    private func receiptID() -> String {
        let detail = app.staticTexts["schedule.receipt-event-id"].firstMatch
        XCTAssertTrue(detail.waitForExistence(timeout: 8))
        return detail.value as? String ?? detail.label
    }

    private func detailLabel(_ name: String) -> String {
        let detail = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", name + ", ")).firstMatch
        XCTAssertTrue(detail.waitForExistence(timeout: 8))
        return detail.label
    }

    private func accessibleText(_ target: XCUIElement) -> String {
        target.label + " " + (target.value as? String ?? "")
    }

    private func assertDuration(_ expected: String, file: StaticString = #filePath, line: UInt = #line) {
        let text = accessibleText(element("schedule.duration-label"))
        XCTAssertTrue(text.contains(expected), text, file: file, line: line)
    }

    private func saveAndReopen(reminder: String) {
        review()
        XCTAssertTrue(detailLabel("Reminder").contains(reminder))
        tap("schedule.save")
        tap("schedule.saved-details")
        XCTAssertTrue(detailLabel("Reminder").contains(reminder))
        XCTAssertEqual(providerEvents().count, 1)
        tap("schedule.edit-saved")
        XCTAssertTrue(app.textFields["schedule.title"].waitForExistence(timeout: 10))
    }

    func testCompactFormZoneAndRecurrencePreserveInputsThroughChildSteps() {
        launch(entry: "--quick-add", ready: "schedule.quick-text")
        enter("TEST Compact seed on 2027-01-15 at 23:30 for 30m", into: "schedule.quick-text")
        tap("schedule.parse-quick-add")
        XCTAssertTrue(app.textFields["schedule.title"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.textFields["schedule.location"].isHittable)
        enter("TEST Compact planning", into: "schedule.title")
        enter("23:30", into: "schedule.time")
        choose("Asia/Kolkata", from: "schedule.time-zone")
        XCTAssertEqual(app.textFields["schedule.end-time"].value as? String, "00:00")
        XCTAssertNotEqual(app.buttons["schedule.date"].value as? String, app.buttons["schedule.last-day"].value as? String)
        assertDuration("30 minutes")
        expandOptions()
        enter("Studio 4", into: "schedule.location")
        enter("Bring sketches", into: "schedule.notes")
        enter("tester@example.org", into: "schedule.guests")
        choose("Weekly", from: "schedule.repeat")
        XCTAssertEqual(element("schedule.guests").value as? String, "tester@example.org")
        XCTAssertTrue(element("schedule.more-options").exists)
        tap("schedule.weekday.4")
        XCTAssertTrue(app.buttons["schedule.weekday.4"].isSelected)
        tap("schedule.repeat-preview")
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "value CONTAINS 'Up to eight occurrences' OR label CONTAINS 'Up to eight occurrences'")).firstMatch.exists)
        capture("phase08-weekly-preview")
        tap("schedule.repeat-preview")
        XCTAssertEqual(app.textFields["schedule.title"].value as? String, "TEST Compact planning")
        XCTAssertEqual(app.textFields["schedule.time"].value as? String, "23:30")
        tap("schedule.compare-zones")
        XCTAssertFalse(app.textFields["schedule.compare-list"].exists)
        tap("schedule.compare-list")
        XCTAssertTrue(app.buttons["America/New York"].isSelected)
        XCTAssertTrue(app.buttons["Europe/London"].isSelected)
        tap("America/New York")
        tap("Europe/London")
        enter("Auckland", into: "picker.search")
        tap("Pacific/Auckland")
        XCTAssertTrue(app.buttons["Pacific/Auckland"].isSelected)
        enter("Los Angeles", into: "picker.search")
        tap("America/Los Angeles")
        XCTAssertTrue(app.buttons["America/Los Angeles"].isSelected)
        tap("picker.done")
        XCTAssertTrue(element("schedule.zone.America/Los_Angeles").exists)
        XCTAssertFalse(element("schedule.zone.Europe/London").exists)
        let home = element("schedule.zone.Asia/Kolkata")
        let abroad = element("schedule.zone.Pacific/Auckland")
        XCTAssertTrue(abroad.waitForExistence(timeout: 5))
        let homeText = accessibleText(home)
        let abroadText = accessibleText(abroad)
        capture("phase08-event-date-zone-preview")
        XCTAssertTrue(homeText.contains("15") && homeText.contains("2027") && homeText.contains("UTC+05:30"), homeText)
        XCTAssertTrue(abroadText.contains("16") && abroadText.contains("2027") && abroadText.contains("UTC+13:00"), abroadText)
        tap("schedule.use-zone-time")
        XCTAssertEqual(app.textFields["schedule.title"].value as? String, "TEST Compact planning")
        expandOptions()
        XCTAssertEqual(app.textFields["schedule.location"].value as? String, "Studio 4")
        XCTAssertEqual(element("schedule.notes").value as? String, "Bring sketches")
        XCTAssertTrue(providerEvents().isEmpty)
        capture("phase08-compact-draft-preserved")
    }

    func testComparisonPickerPersistsSelectionsInEditedDraft() {
        launch()
        enter("TEST World clock", into: "schedule.title")
        choose("Asia/Kolkata", from: "schedule.time-zone")
        tap("schedule.date.next-day")
        review()
        tap("schedule.save")
        tap("schedule.saved-details")
        tap("schedule.edit-saved")
        enter("TEST Revised", into: "schedule.title")
        tap("schedule.compare-zones")
        tap("schedule.compare-list")
        tap("Europe/London")
        tap("America/New York")
        tap("picker.done")
        XCTAssertEqual(app.buttons["schedule.compare-list"].value as? String, "Choose time zones")
        XCTAssertTrue(element("schedule.zone.Asia/Kolkata").exists)
        tap("schedule.compare-list")
        enter("Kolkata", into: "picker.search")
        XCTAssertTrue(app.staticTexts["No matches"].exists)
        tap("picker.clear")
        enter("Tokyo", into: "picker.search")
        app.typeKey(.return, modifierFlags: [])
        XCTAssertTrue(app.buttons["Asia/Tokyo"].isSelected)
        enter("London", into: "picker.search")
        tap("Europe/London")
        tap("picker.done")
        tap("schedule.use-zone-time")
        XCTAssertTrue(app.buttons["schedule.delete"].exists)
        XCTAssertEqual(app.textFields["schedule.title"].value as? String, "TEST Revised")
        app.terminate()
        launch(ready: "schedule.resume")
        tap("schedule.resume")
        XCTAssertEqual(app.textFields["schedule.title"].value as? String, "TEST Revised")
        tap("schedule.compare-zones")
        XCTAssertEqual(app.buttons["schedule.compare-list"].value as? String, "Tokyo, London")
        XCTAssertFalse(element("schedule.zone.America/New_York").exists)
        tap("schedule.compare-list")
        XCTAssertTrue(app.buttons["Asia/Tokyo"].isSelected)
        XCTAssertTrue(app.buttons["Europe/London"].isSelected)
        capture("phase08-multi-zone-dropdown")
        tap("picker.done")
        XCTAssertTrue(element("schedule.zone.Asia/Tokyo").exists)
        XCTAssertTrue(element("schedule.zone.Europe/London").exists)
        XCTAssertEqual(providerEvents().count, 1)
        XCTAssertEqual(providerEvents().first?["summary"] as? String, "TEST World clock")
    }

    func testClockRejectsImpossibleTimesAndExtraDigitsInBothEditors() {
        launch()
        let start = app.textFields["schedule.time"]
        let review = app.buttons["schedule.review"]
        enter("23:59", into: "schedule.time")
        start.typeKey("7", modifierFlags: [])
        XCTAssertEqual(start.value as? String, "23:59")
        XCTAssertTrue(element("schedule.time.warning").exists)
        start.typeKey("a", modifierFlags: .command)
        start.typeKey("2", modifierFlags: [])
        start.typeKey("4", modifierFlags: [])
        XCTAssertEqual(start.value as? String, "2")
        XCTAssertFalse(review.isEnabled)
        enter("12:", into: "schedule.time")
        start.typeKey("6", modifierFlags: [])
        start.typeKey("x", modifierFlags: [])
        XCTAssertEqual(start.value as? String, "12:")
        XCTAssertFalse(review.isEnabled)
        capture("phase08-time-validation")
        start.typeKey("0", modifierFlags: [])
        start.typeKey("5", modifierFlags: [])
        XCTAssertEqual(start.value as? String, "12:05")
        XCTAssertTrue(review.isEnabled)
        tap("schedule.compare-zones")
        let comparison = app.textFields["schedule.compare-time"]
        XCTAssertEqual(comparison.value as? String, "12:05")
        comparison.click()
        comparison.typeKey("a", modifierFlags: .command)
        for key in "00009" { comparison.typeKey(String(key), modifierFlags: []) }
        XCTAssertEqual(comparison.value as? String, "00:00")
        tap("schedule.use-zone-time")
        XCTAssertEqual(start.value as? String, "00:00")
        XCTAssertTrue(providerEvents().isEmpty)
    }

    func testTimedRangePreservesTimesAndReminderThroughEdit() throws {
        launch()
        enter("TEST Workshop", into: "schedule.title")
        choose("Asia/Kolkata", from: "schedule.time-zone")
        tap("schedule.date.next-day")
        enter("09:00", into: "schedule.time")
        XCTAssertEqual(app.textFields["schedule.end-time"].value as? String, "09:30")
        assertDuration("30 minutes")
        let reviewButton = app.buttons["schedule.review"]
        enter("09:00", into: "schedule.end-time")
        XCTAssertFalse(reviewButton.isEnabled)
        app.textFields["schedule.end-time"].typeKey("7", modifierFlags: [])
        XCTAssertEqual(app.textFields["schedule.end-time"].value as? String, "09:00")
        XCTAssertTrue(element("schedule.end-time.warning").exists)
        enter("08:45", into: "schedule.end-time")
        XCTAssertFalse(reviewButton.isEnabled)
        capture("phase08-invalid-end")
        XCTAssertTrue(providerEvents().isEmpty)
        enter("18:00", into: "schedule.end-time")
        XCTAssertTrue(reviewButton.isEnabled)
        tap("schedule.last-day.next-day")
        tap("schedule.last-day.next-day")
        assertDuration("2 days, 9 hours")
        choose("15 minutes before", from: "schedule.reminder")
        tap("schedule.all-day")
        XCTAssertFalse(app.textFields["schedule.time"].exists)
        XCTAssertFalse(app.textFields["schedule.end-time"].exists)
        assertDuration("3 days")
        tap("schedule.all-day")
        XCTAssertEqual(app.textFields["schedule.time"].value as? String, "09:00")
        XCTAssertEqual(app.textFields["schedule.end-time"].value as? String, "18:00")
        XCTAssertEqual(app.buttons["schedule.reminder"].value as? String, "15 minutes before")
        assertDuration("2 days, 9 hours")
        capture("phase08-timed-multi-day")
        saveAndReopen(reminder: "15 minutes before")
        XCTAssertEqual(app.textFields["schedule.time"].value as? String, "09:00")
        XCTAssertEqual(app.textFields["schedule.end-time"].value as? String, "18:00")
        XCTAssertEqual(app.buttons["schedule.reminder"].value as? String, "15 minutes before")
        assertDuration("2 days, 9 hours")
        let event = try XCTUnwrap(providerEvents().first)
        let start = try XCTUnwrap((event["start"] as? [String: Any])?["dateTime"] as? String)
        let end = try XCTUnwrap((event["end"] as? [String: Any])?["dateTime"] as? String)
        let format = Date.ISO8601FormatStyle()
        XCTAssertEqual(try format.parse(end).timeIntervalSince(format.parse(start)), 57 * 3600)
        enter("17:30", into: "schedule.end-time")
        choose("None", from: "schedule.reminder")
        saveAndReopen(reminder: "None")
        XCTAssertEqual(app.textFields["schedule.end-time"].value as? String, "17:30")
        XCTAssertEqual(app.buttons["schedule.reminder"].value as? String, "None")
        XCTAssertEqual(providerEvents().first?["id"] as? String, event["id"] as? String)
    }

    func testInlineAllDayRecurrencePersistsTheReviewedDates() throws {
        launch()
        enter("TEST Planning days", into: "schedule.title")
        enter("09:00", into: "schedule.time")
        tap("schedule.date.next-day")
        tap("schedule.all-day")
        XCTAssertTrue(app.buttons["schedule.last-day"].exists)
        assertDuration("1 day")
        capture("phase08-one-day")
        tap("schedule.last-day.next-day")
        assertDuration("2 days")
        tap("schedule.last-day.next-day")
        assertDuration("3 days")
        tap("schedule.last-day.previous-day")
        assertDuration("2 days")
        choose("On the day", from: "schedule.reminder")
        XCTAssertEqual(app.textFields["schedule.reminder-time"].value as? String, "09:00")
        enter("08:", into: "schedule.reminder-time")
        XCTAssertFalse(app.buttons["schedule.review"].isEnabled)
        enter("08:45", into: "schedule.reminder-time")
        XCTAssertTrue(app.buttons["schedule.review"].isEnabled)
        capture("phase08-multi-day")
        choose("Daily", from: "schedule.repeat")
        tap("schedule.repeat-by-date")
        tap("schedule.repeat-until")
        tap("schedule.repeat-until.next-month")
        tap("schedule.repeat-until.day.15")
        XCTAssertTrue(accessibleText(element("schedule.repeat-until")).contains("15"))
        XCTAssertTrue(providerEvents().isEmpty)
        review()
        XCTAssertTrue(detailLabel("Repeats").contains("Every day"))
        XCTAssertTrue(detailLabel("Reminder").contains("08:45"))
        tap("schedule.save")
        XCTAssertTrue(app.buttons["schedule.saved-details"].waitForExistence(timeout: 10))
        XCTAssertTrue(detailLabel("Reminder").contains("08:45"))
        let events = providerEvents()
        XCTAssertEqual(events.count, 1)
        let event = try XCTUnwrap(events.first)
        let rule = try XCTUnwrap((event["recurrence"] as? [String])?.first)
        XCTAssertTrue(rule.contains("FREQ=DAILY") && rule.contains("UNTIL=") && rule.hasSuffix("15"), rule)
        let start = try XCTUnwrap((event["start"] as? [String: Any])?["date"] as? String)
        let end = try XCTUnwrap((event["end"] as? [String: Any])?["date"] as? String)
        let format = Date.ISO8601FormatStyle().year().month().day()
        let span = try format.parse(end).timeIntervalSince(format.parse(start))
        XCTAssertEqual(span, 2 * 86400)
        tap("schedule.edit-saved")
        XCTAssertTrue(app.buttons["schedule.reminder"].waitForExistence(timeout: 10))
        XCTAssertEqual(app.buttons["schedule.reminder"].value as? String, "On the day")
        XCTAssertEqual(app.textFields["schedule.reminder-time"].value as? String, "08:45")
        assertDuration("2 days")
    }

    func testQuickAddRejectsUnsupportedPhraseAndRequiresAmbiguousDateChoiceBeforeReview() {
        launch(entry: "--quick-add", ready: "schedule.quick-text")
        enter("Meet sometime soon", into: "schedule.quick-text")
        tap("schedule.parse-quick-add")
        XCTAssertTrue(element("schedule.message").waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["schedule.choose-quick-add"].exists)
        XCTAssertTrue(providerEvents().isEmpty)
        enter("TEST Ambiguous on 03/04 at 11am for 45m", into: "schedule.quick-text")
        tap("schedule.parse-quick-add")
        let choices = app.buttons.matching(identifier: "schedule.choose-quick-add")
        XCTAssertEqual(choices.count, 2)
        XCTAssertFalse(app.buttons["schedule.save"].exists)
        XCTAssertTrue(providerEvents().isEmpty)
        capture("phase08-ambiguous-quick-add")
        reveal(choices.firstMatch); choices.firstMatch.click()
        XCTAssertTrue(app.textFields["schedule.title"].waitForExistence(timeout: 8))
        XCTAssertEqual(app.textFields["schedule.title"].value as? String, "TEST Ambiguous")
        XCTAssertEqual(app.textFields["schedule.end-time"].value as? String, "11:45")
        assertDuration("45 minutes")
        review()
        XCTAssertTrue(providerEvents().isEmpty)
        capture("phase08-quick-add-explicit-review")
    }

    func testGoogleCreateConflictReviewCopyReopenEditAndCancelUseOneEventIdentity() throws {
        launch(entry: "--quick-add", ready: "schedule.quick-text")
        prepareNearTermDraft("TEST Calendar lifecycle")
        let clipboardVersion = NSPasteboard.general.changeCount
        review(true)
        XCTAssertTrue(providerEvents().isEmpty)
        XCTAssertEqual(NSPasteboard.general.changeCount, clipboardVersion)
        capture("phase08-conflict-override-review")
        tap("schedule.save")
        XCTAssertTrue(app.buttons["schedule.copy-link"].waitForExistence(timeout: 10))
        XCTAssertEqual(NSPasteboard.general.changeCount, clipboardVersion)
        XCTAssertEqual(providerEvents().count, 1)
        let eventID = providerEvents().first?["id"] as? String
        XCTAssertNotNil(eventID)
        try verifyCopy({ tap("schedule.copy-link") }) { $0 == "https://meet.google.com/abc-defg-hij" }
        tap("schedule.saved-details")
        XCTAssertEqual(receiptID(), eventID)
        try verifyCopy({ tap("schedule.copy-details") }) { $0.contains("TEST Calendar lifecycle") }
        capture("phase08-saved-receipt")
        tap("Back to my day")
        tap("TEST Calendar lifecycle")
        tap("schedule.edit")
        enter("TEST Edited lifecycle", into: "schedule.title")
        review()
        tap("schedule.save")
        XCTAssertTrue(app.buttons["schedule.saved-details"].waitForExistence(timeout: 10))
        tap("schedule.saved-details")
        XCTAssertEqual(receiptID(), eventID)
        let confirmedWhen = detailLabel("When")
        XCTAssertEqual(providerEvents().count, 1)
        XCTAssertEqual(providerEvents().first?["summary"] as? String, "TEST Edited lifecycle")
        tap("Back to my day")
        tap("TEST Edited lifecycle")
        tap("schedule.edit")
        enter("", into: "schedule.title")
        enter("12:", into: "schedule.time")
        XCTAssertFalse(app.buttons["schedule.review"].isEnabled)
        tap("schedule.delete")
        XCTAssertTrue(app.buttons["schedule.confirm-delete"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.descendants(matching: .any)["Title, TEST Edited lifecycle"].exists)
        XCTAssertEqual(detailLabel("When"), confirmedWhen)
        XCTAssertEqual(providerEvents().count, 1)
        capture("phase08-final-cancellation-confirmation")
        tap("schedule.confirm-delete")
        XCTAssertTrue(app.staticTexts["The meeting is canceled."].waitForExistence(timeout: 10))
        XCTAssertTrue(providerEvents().isEmpty)
        capture("phase08-cancellation-confirmed")
    }

    func testUnknownCreateRestoresDraftAfterRestartAndReconcilesWithoutDuplicate() {
        launch(["--google-event-timeout"], entry: "--quick-add", ready: "schedule.quick-text")
        prepareNearTermDraft("TEST Restart recovery")
        let expectedEnd = app.textFields["schedule.end-time"].value as? String
        choose("At start", from: "schedule.reminder")
        review()
        tap("schedule.save")
        XCTAssertTrue(app.buttons["schedule.check-result"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["schedule.retry-create"].exists)
        XCTAssertEqual(providerEvents().count, 1)
        let eventID = providerEvents().first?["id"] as? String
        capture("phase08-unknown-create-before-restart")
        app.terminate()
        launch(["--google-event-timeout"], ready: "schedule.check-result")
        XCTAssertFalse(app.buttons["schedule.retry-create"].exists)
        XCTAssertEqual(providerEvents().count, 1)
        tap("Return to draft")
        XCTAssertEqual(app.textFields["schedule.title"].value as? String, "TEST Restart recovery")
        XCTAssertEqual(app.textFields["schedule.end-time"].value as? String, expectedEnd)
        XCTAssertEqual(app.buttons["schedule.reminder"].value as? String, "At start")
        assertDuration("45 minutes")
        app.terminate()
        launch(["--google-event-timeout"], ready: "schedule.check-result")
        tap("schedule.check-result")
        XCTAssertTrue(app.buttons["schedule.saved-details"].waitForExistence(timeout: 10))
        tap("schedule.saved-details")
        XCTAssertEqual(receiptID(), eventID)
        XCTAssertTrue(detailLabel("Reminder").contains("At start"))
        XCTAssertEqual(providerEvents().count, 1)
        capture("phase08-reconciled-original-event-after-restart")
    }

    func testSavedMeetingDoesNotBecomeNextDraftAndUnsavedWorkSurvivesRestart() throws {
        launch()
        enter("TEST First", into: "schedule.title")
        expandOptions()
        enter("Alice@Example.test", into: "schedule.guests")
        tap("schedule.invite-confirm")
        review()
        tap("schedule.save")
        XCTAssertTrue(app.buttons["schedule.saved-details"].waitForExistence(timeout: 10))
        tap("Back to my day")
        tap("schedule.begin")
        XCTAssertTrue(app.textFields["schedule.title"].waitForExistence(timeout: 8))
        XCTAssertEqual(app.textFields["schedule.title"].value as? String, "")
        XCTAssertFalse(app.buttons["schedule.delete"].exists)
        enter("TEST Second", into: "schedule.title")
        tap("Back to meetings")
        app.terminate()
        launch()
        XCTAssertEqual(app.textFields["schedule.title"].value as? String, "TEST Second")
        review()
        tap("schedule.save")
        XCTAssertTrue(app.buttons["schedule.saved-details"].waitForExistence(timeout: 10))
        XCTAssertEqual(Set(providerEvents().compactMap { $0["summary"] as? String }), ["TEST First", "TEST Second"])
        app.terminate()
        launch()
        XCTAssertEqual(app.textFields["schedule.title"].value as? String, "")
        XCTAssertFalse(app.buttons["schedule.delete"].exists)
        tap("Back to meetings")
        tap("google.start")
        XCTAssertTrue(app.buttons["google.compose-event"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["google.continue-draft"].exists)
    }

    func testQuickAddCannotSilentlyReplaceAFormOrLoseUnparsedText() {
        launch()
        enter("TEST Existing", into: "schedule.title")
        tap("Back to meetings")
        tap("schedule.quick-add")
        tap("schedule.resume")
        XCTAssertEqual(app.textFields["schedule.title"].value as? String, "TEST Existing")
        tap("Back to meetings")
        tap("schedule.quick-add")
        tap("schedule.discard")
        enter("TEST Unparsed", into: "schedule.quick-text")
        tap("Back to meetings")
        tap("schedule.begin")
        tap("schedule.resume")
        XCTAssertEqual(app.textFields["schedule.quick-text"].value as? String, "TEST Unparsed")
        tap("Use the full form")
        XCTAssertEqual(app.textFields["schedule.title"].value as? String, "TEST Unparsed")
        XCTAssertTrue(providerEvents().isEmpty)
    }

    func testUntouchedFormUsesNewCalendarSelection() {
        launch()
        tap("Back to meetings")
        tap("tab.calendar")
        let day = Calendar.current.component(.day, from: .now) < 15 ? 23 : 8
        tap("calendar.day.\(day)")
        tap("schedule.selected-date")
        tap("schedule.date")
        XCTAssertTrue(app.buttons["schedule.date.day.\(day)"].isSelected)
        tap("schedule.date.day.\(day)")
        enter("TEST Unfinished", into: "schedule.title")
        for action in ["schedule.resume", "schedule.discard"] {
            tap("Back to meetings")
            tap("tab.calendar")
            tap("calendar.day.\(day + 1)")
            tap("schedule.selected-date")
            tap(action)
            let resume = action == "schedule.resume"
            XCTAssertEqual(app.textFields["schedule.title"].value as? String, resume ? "TEST Unfinished" : "")
            tap("schedule.date")
            let selected = resume ? day : day + 1
            XCTAssertTrue(app.buttons["schedule.date.day.\(selected)"].isSelected)
            tap("schedule.date.day.\(selected)")
        }
        XCTAssertTrue(providerEvents().isEmpty)
    }

    func testUnsupportedSeriesCannotReplaceTheOccurrenceOrDropItsExceptions() throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let start = Date.now.addingTimeInterval(300)
        let zone = TimeZone.current.identifier
        let rules = ["RRULE:FREQ=WEEKLY;COUNT=6", "EXDATE:" + start.addingTimeInterval(604800).ISO8601Format().filter { $0 != ":" && $0 != "-" }]
        let time = ["dateTime": start.ISO8601Format(), "timeZone": zone]
        var occurrence: [String: Any] = [
            "id": "instance42", "iCalUID": "series@example.test", "etag": "v1", "status": "confirmed",
            "summary": "TEST Instance", "organizer": ["self": true], "start": time,
            "end": ["dateTime": start.addingTimeInterval(1800).ISO8601Format(), "timeZone": zone]
        ]
        var series = occurrence
        series["id"] = "series42"
        series["summary"] = "TEST Master"
        series["recurrence"] = rules
        occurrence["recurringEventId"] = "series42"
        occurrence["originalStartTime"] = time
        let records = ["one/series42": series, "one/instance42": occurrence]
        let data = try JSONSerialization.data(withJSONObject: ["records": records, "version": 1])
        try data.write(to: directory.appendingPathComponent("controlled-google-events.json"))
        launch()
        enter("TEST Previous", into: "schedule.title")
        tap("Back to meetings")
        tap("TEST Instance")
        tap("schedule.edit")
        tap("schedule.resume")
        XCTAssertEqual(app.textFields["schedule.title"].value as? String, "TEST Previous")
        tap("Back to meetings")
        tap("TEST Instance")
        tap("schedule.edit")
        tap("schedule.discard")
        tap("schedule.scope.series")
        XCTAssertTrue(element("schedule.message").waitForExistence(timeout: 8))
        XCTAssertFalse(app.buttons["schedule.scope.series"].exists)
        XCTAssertFalse(app.buttons["Return to draft"].exists)
        tap("schedule.scope.occurrence")
        XCTAssertEqual(app.textFields["schedule.title"].value as? String, "TEST Instance")
        enter("TEST Moved", into: "schedule.title")
        review()
        tap("schedule.save")
        XCTAssertTrue(app.buttons["schedule.saved-details"].waitForExistence(timeout: 10))
        let master = try XCTUnwrap(providerEvents().first { $0["id"] as? String == "series42" })
        XCTAssertEqual(master["recurrence"] as? [String], rules)
        XCTAssertEqual(master["summary"] as? String, "TEST Master")
        XCTAssertEqual(providerEvents().first { $0["id"] as? String == "instance42" }?["summary"] as? String, "TEST Moved")
    }

    func testRejectedWriteKeepsEditableDraftWithoutCreatingAnEvent() {
        launch(["--google-write-denied"])
        enter("TEST Keep rejected draft", into: "schedule.title")
        review()
        tap("schedule.save")
        XCTAssertTrue(app.buttons["schedule.check-result"].waitForExistence(timeout: 10))
        XCTAssertTrue(element("schedule.message").exists)
        XCTAssertTrue(providerEvents().isEmpty)
        capture("phase08-rejected-write-preserves-draft")
        tap("Return to draft")
        XCTAssertEqual(app.textFields["schedule.title"].value as? String, "TEST Keep rejected draft")
        enter("TEST Corrected rejected draft", into: "schedule.title")
        XCTAssertTrue(providerEvents().isEmpty)
    }

    func testPendingMeetCheckUsesExistingEventAndDoesNotExposeCreateRetry() {
        launch(["--google-conference-pending"])
        enter("TEST Pending Meet", into: "schedule.title")
        review()
        tap("schedule.save")
        XCTAssertTrue(app.buttons["schedule.check-conference"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["schedule.retry-create"].exists)
        XCTAssertFalse(app.buttons["schedule.repair-conference"].exists)
        XCTAssertEqual(providerEvents().count, 1)
        let eventID = providerEvents().first?["id"] as? String
        capture("phase08-event-saved-meet-pending")
        tap("schedule.check-conference")
        XCTAssertTrue(app.buttons["schedule.copy-link"].waitForExistence(timeout: 10))
        XCTAssertEqual(providerEvents().count, 1)
        tap("schedule.saved-details")
        XCTAssertEqual(receiptID(), eventID)
        XCTAssertTrue(app.descendants(matching: .any)["Call, Google Meet link ready"].exists)
        capture("phase08-existing-event-meet-ready")
    }

    func testFailedMeetRepairsConferenceOnlyAndKeepsTheExistingEventIdentity() {
        launch(["--google-conference-failure"])
        enter("TEST Repair failed Meet", into: "schedule.title")
        expandOptions()
        enter("guest@example.test", into: "schedule.guests")
        tap("schedule.invite-confirm")
        review()
        tap("schedule.save")
        XCTAssertTrue(app.buttons["schedule.repair-conference"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["schedule.retry-create"].exists)
        XCTAssertEqual(providerEvents().count, 1)
        let eventID = providerEvents().first?["id"] as? String
        let invitations = detailLabel("Invitations")
        XCTAssertTrue(invitations.contains("accepted"))
        capture("phase08-event-saved-meet-failed")
        tap("schedule.repair-conference")
        XCTAssertTrue(app.buttons["schedule.copy-link"].waitForExistence(timeout: 10))
        XCTAssertEqual(providerEvents().count, 1)
        tap("schedule.saved-details")
        XCTAssertEqual(receiptID(), eventID)
        let repairedInvitations = detailLabel("Invitations")
        XCTAssertTrue(repairedInvitations.contains("earlier invitation request was accepted"))
        XCTAssertTrue(repairedInvitations.contains("sent no new invitations"))
        XCTAssertTrue(repairedInvitations.contains("Email delivery is not confirmed"))
        XCTAssertTrue(app.descendants(matching: .any)["Call, Google Meet link ready"].exists)
        capture("phase08-existing-event-meet-repaired")
        tap("schedule.edit-saved")
        XCTAssertTrue(app.textFields["schedule.title"].waitForExistence(timeout: 10))
        expandOptions()
        enter("", into: "schedule.guests")
        let removalConfirmation = element("schedule.invite-confirm")
        XCTAssertTrue(removalConfirmation.waitForExistence(timeout: 5))
        XCTAssertTrue(removalConfirmation.label.lowercased().contains("remov"))
        XCTAssertEqual((providerEvents().first?["attendees"] as? [[String: Any]])?.count, 1)
        tap("schedule.review")
        XCTAssertTrue(element("schedule.message").waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["schedule.save"].exists)
        XCTAssertEqual((providerEvents().first?["attendees"] as? [[String: Any]])?.count, 1)
        tap("schedule.invite-confirm")
        review()
        XCTAssertTrue(detailLabel("Guests").contains("Remove all guests"))
        capture("phase08-remove-all-guests-reviewed")
        tap("schedule.save")
        XCTAssertTrue(app.buttons["schedule.saved-details"].waitForExistence(timeout: 10))
        XCTAssertEqual(providerEvents().count, 1)
        XCTAssertEqual((providerEvents().first?["attendees"] as? [[String: Any]])?.count, 0)
        tap("schedule.saved-details")
        XCTAssertEqual(receiptID(), eventID)
        XCTAssertTrue(detailLabel("Invitations").contains("accepted"))
        capture("phase08-all-guests-removed-same-event")
    }
}
