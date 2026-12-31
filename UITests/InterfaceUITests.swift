import CryptoKit
import XCTest

@MainActor
final class InterfaceUITests: MorrowUITestCase {
    private let app = XCUIApplication()
    private let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)

    override func tearDown() async throws {
        app.terminate()
        try? FileManager.default.removeItem(at: directory)
        let suffix = SHA256.hash(data: Data(directory.path.utf8)).map { String(format: "%02x", $0) }.joined()
        UserDefaults.standard.removePersistentDomain(forName: "com.karthiknadar.clove.test." + suffix)
        try await super.tearDown()
    }

    private func start(_ appearance: String) {
        app.launchArguments = ["--ui-testing", "--local-test-backend", "--google-test-backend",
                               "--skip-onboarding", "--license-unlocked-fixture",
                               "--data-directory", directory.path, "-attention.statusMode", "iconOnly", "--appearance", appearance]
        app.launchAnchoredPopover(pinned: false)
        XCTAssertTrue(app.buttons["schedule.begin"].waitForExistence(timeout: 12))
    }

    private func capture(_ name: String, in element: XCUIElement) {
        let attachment = XCTAttachment(screenshot: element.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func type(_ text: String, in field: XCUIElement) {
        field.click()
        for character in text { field.typeKey(String(character), modifierFlags: []) }
        XCTAssertEqual(field.value as? String, text)
    }

    func testCalendarConnectionsShareOneRowAndOpenTheirSetupScreens() {
        app.launchArguments = ["--ui-testing", "--local-test-backend", "--provider-test-backend",
                               "--calendar-undetermined", "--skip-onboarding", "--license-unlocked-fixture",
                               "--data-directory", directory.path, "--appearance", "Light"]
        app.launchAnchoredPopover(pinned: false)
        let apple = app.buttons["calendar.connect"]
        let google = app.buttons["calendar.connect-google"]
        XCTAssertTrue(apple.waitForExistence(timeout: 8))
        XCTAssertTrue(google.waitForExistence(timeout: 8))
        XCTAssertEqual(apple.frame.midY, google.frame.midY, accuracy: 1)
        XCTAssertEqual(apple.frame.width, google.frame.width, accuracy: 1)
        XCTAssertLessThan(apple.frame.maxX, google.frame.minX)
        capture("calendar-connections", in: app.descendants(matching: .popover).firstMatch)

        google.click()
        XCTAssertTrue(app.buttons["provider.connect-google"].waitForExistence(timeout: 5))
        app.buttons["provider.back"].click()
        XCTAssertTrue(apple.waitForExistence(timeout: 5))
        apple.click()
        XCTAssertTrue(app.buttons["calendar.request-access"].waitForExistence(timeout: 5))
    }

    func testTabSwitchesResizeDirectlyToContent() throws {
        let report = directory.appendingPathComponent("presentation.json")
        app.launchArguments = ["--ui-testing", "--local-test-backend", "--calendar-denied", "--skip-onboarding",
                               "--license-unlocked-fixture", "--data-directory", directory.path, "--show-popover",
                               "-attention.statusMode", "iconOnly",
                               "--presentation-report", report.path]
        app.launch()
        app.activate()
        if !app.buttons["shell.pin"].exists {
            app.menuBars.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.75, dy: 0)).hover()
        }
        XCTAssertTrue(app.buttons["schedule.begin"].waitForExistence(timeout: 12))
        app.buttons["tab.meetings"].hover()
        let popover = app.descendants(matching: .popover).firstMatch
        let initial = popover.frame
        let tabsOffset = app.buttons["tab.meetings"].frame.minY - initial.minY
        let calendar = ("calendar", "month", "2")
        let links = ("rooms", "rooms", "3")
        let meetings = ("meetings", "today", "1")
        for (index, (tab, screen, key)) in [calendar, links, meetings, links, calendar, meetings].enumerated() {
            let button = app.buttons["tab." + tab]
            let previous = popover.frame
            if index < 3 { button.click() }
            else { app.typeKey(key, modifierFlags: .command) }
            XCTAssertTrue(button.isSelected)
            let snapshot = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: report)) as? [String: Any])
            XCTAssertEqual(snapshot["screen"] as? String, screen)
            let heights = try XCTUnwrap(snapshot["navigation_heights"] as? [Double])
            XCTAssertEqual(heights.count, 2, "Expected a single direct resize on \(tab), got \(heights)")
            let frame = popover.frame
            let delta = try XCTUnwrap(heights.last) - XCTUnwrap(heights.first)
            XCTAssertEqual(frame.height - previous.height, delta, accuracy: 1)
            XCTAssertEqual(button.frame.minY - frame.minY, tabsOffset, accuracy: 1)
            XCTAssertEqual(frame.width, initial.width, accuracy: 1)
        }
        XCTAssertEqual(popover.frame.height, initial.height, accuracy: 1)
    }

    func testEventBackPreservesSearchAndResetsOriginForMeetings() {
        start("Dark")
        app.buttons["agenda.search"].click()
        let field = app.textFields["search.query"]
        type("future", in: field)
        let result = app.buttons["TEST Future meeting"]
        XCTAssertTrue(result.waitForExistence(timeout: 5))
        for _ in 0..<2 {
            result.click()
            app.buttons["Back to search"].click()
            XCTAssertTrue(field.waitForExistence(timeout: 5))
            XCTAssertEqual(field.value as? String, "future")
            XCTAssertTrue(result.waitForExistence(timeout: 5))
            XCTAssertFalse(app.buttons["TEST Multi-day"].exists)
        }
        app.buttons["search.back"].click()
        app.buttons["attention.open-current"].click()
        app.buttons["attention.details"].click()
        app.buttons["Back to meetings"].click()
        XCTAssertTrue(app.buttons["tab.meetings"].isSelected)
        app.buttons["Details"].click()
        app.buttons["Back to meetings"].click()
        XCTAssertTrue(app.buttons["tab.meetings"].isSelected)
    }

    func testEventBackPreservesSelectedCalendarDayAcrossTimedAndMultiDayEvents() throws {
        start("Light")
        app.buttons["tab.calendar"].click()
        let calendar = Calendar.current
        let today = Date.now
        let tomorrow = try XCTUnwrap(calendar.date(byAdding: .day, value: 1, to: today))
        if !calendar.isDate(today, equalTo: tomorrow, toGranularity: .month) {
            app.buttons["calendar.next"].click()
        }
        let day = app.buttons["calendar.day.\(calendar.component(.day, from: tomorrow))"]
        day.click()
        let dateLabel = day.label
        for title in ["TEST Future meeting", "TEST Multi-day"] {
            let result = app.buttons[title]
            XCTAssertTrue(result.waitForExistence(timeout: 5))
            result.click()
            app.buttons["Back to calendar"].click()
            XCTAssertTrue(app.buttons["tab.calendar"].isSelected)
            XCTAssertTrue(day.isSelected)
            XCTAssertEqual(day.label, dateLabel)
            XCTAssertTrue(app.buttons["TEST Future meeting"].exists)
        }
    }

    func testMeetingCalendarSelectsDaysWithoutLeavingTheDraft() {
        start("Dark")
        let popover = app.descendants(matching: .popover).firstMatch
        app.buttons["schedule.quick-add"].click()
        type("Planning on 2028-01-31 at 23:30 for 30m", in: app.textFields["schedule.quick-text"])
        app.buttons["schedule.parse-quick-add"].click()
        let date = app.buttons["schedule.date"]
        XCTAssertTrue(date.waitForExistence(timeout: 5))
        let original = date.value as? String
        let height = popover.frame.height
        let dateBottom = date.frame.maxY
        date.click()
        XCTAssertTrue(app.buttons["schedule.date.day.31"].isSelected)
        XCTAssertEqual(popover.frame.height, height, accuracy: 1)
        capture("Schedule-calendar-selection", in: popover)
        XCTAssertGreaterThan(app.buttons["schedule.date.today"].frame.minY, dateBottom)
        app.buttons["schedule.date.next-month"].click()
        XCTAssertFalse(app.buttons["schedule.date.day.30"].exists)
        capture("Schedule-calendar-dark", in: popover)
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertEqual(date.value as? String, original)
        date.click()
        XCTAssertTrue(app.buttons["schedule.date.day.31"].isSelected)
        app.buttons["schedule.date.next-month"].click()
        app.buttons["schedule.date.day.29"].click()
        XCTAssertFalse(app.buttons["schedule.date.today"].exists)
        let leapDay = date.value as? String
        XCTAssertTrue(leapDay?.contains("29") == true)
        app.buttons["schedule.date.next-day"].click()
        let march = date.value as? String
        XCTAssertNotEqual(march, leapDay)
        app.buttons["schedule.date.previous-day"].click()
        XCTAssertEqual(date.value as? String, leapDay)
        date.click()
        app.typeKey(.rightArrow, modifierFlags: [])
        app.typeKey(.return, modifierFlags: [])
        XCTAssertEqual(date.value as? String, march)
        XCTAssertEqual(app.textFields["schedule.title"].value as? String, "Planning")
        XCTAssertEqual(app.textFields["schedule.time"].value as? String, "23:30")
        XCTAssertEqual(popover.frame.height, height, accuracy: 1)
        app.buttons["schedule.repeat"].click()
        app.buttons["Weekly"].click()
        XCTAssertTrue(app.buttons["schedule.weekday.4"].waitForExistence(timeout: 5))
        app.buttons["Increase repeat interval"].click()
        XCTAssertTrue(app.staticTexts["Every 2 weeks"].exists)
        app.buttons["schedule.weekday.4"].click()
        capture("Schedule-weekly-dark", in: popover)
        app.buttons["schedule.repeat"].click()
        app.buttons["Does not repeat"].click()
        XCTAssertFalse(app.buttons["schedule.weekday.4"].exists)
        XCTAssertEqual(date.value as? String, march)
    }

    func testAllSettingsPanesKeepNavigationAndSelection() {
        start("Dark")
        app.buttons["shell.settings"].click()
        let window = app.windows["window.settings"]
        XCTAssertTrue(window.waitForExistence(timeout: 5))
        let panes = ["general", "appearance", "shortcuts", "accounts", "calendar-settings", "notifications",
                     "routing", "link-rules", "license-settings", "privacy", "diagnostics", "update"]
        for pane in panes {
            let button = window.buttons["settings.nav." + pane]
            XCTAssertTrue(button.isHittable, pane)
            button.click()
            let selected = XCTNSPredicateExpectation(predicate: NSPredicate(format: "selected == YES"), object: button)
            XCTAssertEqual(XCTWaiter.wait(for: [selected], timeout: 4), .completed, pane)
            XCTAssertTrue(window.scrollViews["settings.detail"].exists)
            XCTAssertTrue(window.buttons["settings.nav.general"].exists)
            if pane == "privacy" {
                for disclosure in ["after you disconnect", "without additional encryption", "Morrow Mac", "available Chrome profiles"] {
                    XCTAssertTrue(window.staticTexts.matching(NSPredicate(format: "value CONTAINS %@", disclosure)).firstMatch.exists, disclosure)
                }
            }
            capture("Settings-" + pane, in: window)
        }
    }

    func testSavedLinksStartsMeetAndTimeZoneSearchPreservesDraft() {
        start("Light")
        let popover = app.descendants(matching: .popover).firstMatch
        capture("Meetings", in: popover)
        app.buttons["tab.rooms"].click()
        app.buttons["google.start"].click()
        XCTAssertTrue(app.buttons["google.host"].waitForExistence(timeout: 5))
        app.buttons["google.host"].click()
        let selected = app.buttons.matching(NSPredicate(format: "selected == YES")).firstMatch
        XCTAssertTrue(selected.waitForExistence(timeout: 5))
        capture("Host-account", in: popover)
        selected.click()
        app.buttons["google.compose-event"].click()
        let title = app.textFields["schedule.title"]
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        type("Calendar review", in: title)
        capture("New-meeting", in: popover)
        app.buttons["schedule.repeat"].click()
        XCTAssertTrue(app.buttons["Weekly"].waitForExistence(timeout: 5))
        capture("Schedule-repeat-options", in: popover)
        app.buttons["Weekly"].click()
        XCTAssertTrue(app.buttons["schedule.weekday.4"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.buttons["schedule.repeat"].value as? String, "Weekly")
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        app.buttons["schedule.time-zone"].click()
        let search = app.textFields["picker.search"]
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        type("Auckland", in: search)
        capture("TimeZone-search", in: popover)
        app.buttons["Pacific/Auckland"].click()
        XCTAssertEqual(app.buttons["schedule.time-zone"].value as? String, "Pacific/Auckland")
        XCTAssertEqual(title.value as? String, "Calendar review")
        XCTAssertFalse(app.windows["window.editor"].exists)
        XCTAssertFalse(search.exists)
        app.buttons["schedule.time-zone"].click()
        let zone = app.buttons["Pacific/Auckland"]
        XCTAssertTrue(zone.waitForExistence(timeout: 5))
        XCTAssertTrue(zone.isSelected)
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(title.isHittable)
    }
}
