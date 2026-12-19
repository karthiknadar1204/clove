import XCTest

@MainActor
final class AppearanceUITests: MorrowUITestCase {

    func testPrimaryScreensInBothAppearancesAndLargerText() {
        continueAfterFailure = false
        for appearance in ["Light", "Dark"] {
            for large in [false, true] {
                let app = XCUIApplication()
                app.launchArguments = ["--fixtures", "--ui-testing", "--appearance", appearance]
                if large { app.launchArguments.append("--large-text") }
                app.launch()
                app.openMorrowPopover()
                for tab in ["meetings", "calendar", "rooms"] {
                    app.buttons["tab." + tab].click()
                    XCTAssertTrue(app.staticTexts["development.fixture-label"].exists)
                    let popover = app.descendants(matching: .popover).firstMatch
                    XCTAssertTrue(popover.exists)
                    let attachment = XCTAttachment(screenshot: popover.screenshot())
                    attachment.name = "native-" + appearance.lowercased() + (large ? "-large-" : "-normal-") + tab
                    attachment.lifetime = .keepAlways
                    add(attachment)
                }
                app.terminate()
            }
        }
    }
}
