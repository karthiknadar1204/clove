import XCTest

@MainActor
final class AccessibilityUITests: MorrowUITestCase {

    func testPrimaryActionsHaveAccessibleDescriptions() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--fixtures", "--ui-testing", "--appearance", "Light"]
        app.launch()
        app.openMorrowPopover()
        XCTAssertTrue(app.buttons["shell.pin"].waitForExistence(timeout: 5))
        for tab in ["meetings", "calendar", "rooms"] {
            app.buttons["tab." + tab].click()
            try app.performAccessibilityAudit(for: [.contrast, .sufficientElementDescription, .action, .parentChild])
        }
    }

    func testLongTitlesWrapAtLargerText() {
        let app = XCUIApplication()
        app.launchArguments = ["--fixtures", "--ui-testing", "--appearance", "Light", "--large-text", "--long-titles"]
        app.launch()
        app.openMorrowPopover()
        XCTAssertTrue(app.buttons["shell.pin"].waitForExistence(timeout: 5))
        let title = app.staticTexts["Accessibility and international customer onboarding review with the extended design team"]
        XCTAssertTrue(title.exists)
        XCTAssertGreaterThan(title.frame.height, 45, "The title must wrap rather than truncate to one line")
        capture(app, name: "native-light-long-meeting")
        app.buttons["tab.rooms"].click()
        let room = app.buttons["International customer onboarding and accessibility design team room"]
        XCTAssertTrue(room.exists)
        XCTAssertGreaterThan(room.frame.height, 25)
        capture(app, name: "native-light-long-room")
    }

    private func capture(_ app: XCUIApplication, name: String) {
        let attachment = XCTAttachment(screenshot: app.descendants(matching: .popover).firstMatch.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
