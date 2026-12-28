import CryptoKit
import XCTest

@MainActor
final class UpdatePreferencesUITests: MorrowUITestCase {
    func testUpdatesAndNoticesRemainAvailableWithoutActivation() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let app = XCUIApplication()
        defer {
            app.terminate()
            try? FileManager.default.removeItem(at: directory)
            let suffix = SHA256.hash(data: Data(directory.path.utf8)).map { String(format: "%02x", $0) }.joined()
            UserDefaults.standard.removePersistentDomain(forName: "com.karthiknadar.clove.test." + suffix)
        }
        app.launchArguments = ["--ui-testing", "--local-test-backend", "--data-directory", directory.path,
                               "--skip-onboarding", "--license-settings", "--appearance", "Dark"]
        app.launch()
        app.activate()
        let updates = app.buttons["settings.nav.update"]
        XCTAssertTrue(updates.waitForExistence(timeout: 8))
        updates.click()
        XCTAssertTrue(app.staticTexts["updates.unavailable"].waitForExistence(timeout: 4))
        XCTAssertFalse(app.buttons["updates.check"].exists)
        XCTAssertTrue(app.staticTexts["Release notes"].exists)
        let settings = app.windows["window.settings"]
        let capture = XCTAttachment(screenshot: settings.screenshot())
        capture.name = "Private update settings"
        capture.lifetime = .keepAlways
        add(capture)
        let notices = app.buttons["Open-source licenses"]
        XCTAssertTrue(notices.waitForExistence(timeout: 4))
        if !notices.isHittable { settings.scrollViews["settings.detail"].swipeUp() }
        notices.click()
        let licenses = app.staticTexts
        XCTAssertTrue(licenses.matching(NSPredicate(format: "value CONTAINS %@", "Andy Matuschak")).firstMatch.waitForExistence(timeout: 5))
        app.radioButtons["AppAuth"].click()
        XCTAssertTrue(licenses.matching(NSPredicate(format: "value CONTAINS %@", "Apache License")).firstMatch.waitForExistence(timeout: 5))
        app.buttons["Done"].click()
        app.buttons["License and recovery"].click()
        XCTAssertTrue(app.buttons["license.enter"].waitForExistence(timeout: 5))
    }
}
