import XCTest

@MainActor
final class MorrowShellUITests: MorrowUITestCase {

    func testTabsPinningAndEscape() {
        let app = XCUIApplication()
        app.launchArguments = ["--fixtures", "--ui-testing", "--appearance", "Light"]
        app.launch()
        app.openMorrowPopover()
        XCTAssertTrue(app.buttons["shell.pin"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["development.fixture-label"].exists)
        app.buttons["tab.calendar"].click()
        XCTAssertTrue(app.buttons["calendar.next"].exists)
        app.buttons["tab.rooms"].click()
        XCTAssertTrue(app.buttons["Edit Design team room"].exists)
        app.buttons["tab.meetings"].click()
        app.buttons["shell.pin"].click()
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(app.buttons["shell.pin"].exists, "Pinning preserves the popover on Escape")
        app.buttons["shell.pin"].click()
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertFalse(app.buttons["shell.pin"].waitForExistence(timeout: 1))
        let status = app.descendants(matching: .any)["morrow.status"]
        XCTAssertTrue(status.exists)
        status.click()
        XCTAssertTrue(app.buttons["shell.pin"].waitForExistence(timeout: 3))
        app.terminate()
    }

    func testDraftSurvivesCompanionClosure() {
        let app = XCUIApplication()
        app.launchArguments = ["--fixtures", "--ui-testing", "--appearance", "Light"]
        app.launch()
        app.openMorrowPopover()
        app.typeKey("n", modifierFlags: [.command, .shift])
        let field = app.textFields["draft.title"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.click()
        field.typeKey("a", modifierFlags: .command)
        for key in "Clove" { field.typeKey(String(key), modifierFlags: []) }
        XCTAssertEqual(field.value as? String, "Clove")
        app.windows["window.editor"].buttons[XCUIIdentifierCloseWindow].click()
        XCTAssertTrue(app.descendants(matching: .any)["morrow.status"].waitForExistence(timeout: 5))
        app.typeKey("n", modifierFlags: [.command, .shift])
        XCTAssertEqual(app.textFields["draft.title"].value as? String, "Clove")
        app.buttons["Cancel"].click()
        XCTAssertFalse(app.windows["window.editor"].exists)
        app.typeKey("n", modifierFlags: [.command, .shift])
        XCTAssertEqual(app.textFields["draft.title"].value as? String, "Clove")
        app.terminate()
    }

    func testLaterPhaseActionExplainsItsBoundary() {
        let app = XCUIApplication()
        app.launchArguments = ["--fixtures", "--ui-testing"]
        app.launch()
        app.openMorrowPopover()
        XCTAssertTrue(app.buttons["meeting.join"].waitForExistence(timeout: 10))
        app.buttons["meeting.join"].click()
        let notice = app.staticTexts["shell.notice"]
        XCTAssertTrue(notice.waitForExistence(timeout: 3))
        XCTAssertTrue((notice.value as? String ?? notice.label).contains("No provider request"))
        app.buttons["Dismiss feature availability notice"].click()
        XCTAssertFalse(notice.exists)
        app.terminate()
    }

    func testKeyboardTabsAndOutsideClickPolicy() {
        let app = XCUIApplication()
        app.launchArguments = ["--fixtures", "--ui-testing"]
        app.launch()
        app.openMorrowPopover()
        XCTAssertTrue(app.buttons["shell.pin"].waitForExistence(timeout: 5))
        app.typeKey("2", modifierFlags: .command)
        XCTAssertTrue(app.buttons["calendar.next"].exists)
        app.typeKey("3", modifierFlags: .command)
        XCTAssertTrue(app.buttons["Edit Design team room"].exists)
        app.buttons["shell.pin"].click()
        app.buttons["shell.settings"].click()
        let settings = app.windows["window.settings"]
        XCTAssertTrue(settings.waitForExistence(timeout: 3))
        settings.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.02)).click()
        XCTAssertTrue(app.buttons["shell.pin"].exists)
        app.buttons["shell.pin"].click()
        settings.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.02)).click()
        XCTAssertFalse(app.buttons["shell.pin"].waitForExistence(timeout: 1))
        app.terminate()
    }
}
