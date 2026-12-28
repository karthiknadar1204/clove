import CryptoKit
import XCTest

@MainActor
final class UpdatePreferencesUITests: MorrowUITestCase {
    func testUpdatesRemainAvailableWithoutActivationAndKeepLicensingSeparate() throws {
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
        app.activate()
        updates.click()
        XCTAssertTrue(app.staticTexts["updates.unavailable"].waitForExistence(timeout: 4))
        XCTAssertFalse(app.buttons["updates.check"].exists)
        XCTAssertTrue(app.staticTexts["Release notes"].exists)
        let settings = app.windows["window.settings"]
        let capture = XCTAttachment(screenshot: settings.screenshot())
        capture.name = "Private update settings"
        capture.lifetime = .keepAlways
        add(capture)
        XCTAssertTrue(settings.staticTexts["Signed updates"].exists)
        XCTAssertFalse(settings.buttons["Open-source licenses"].exists)
        XCTAssertFalse(settings.buttons["License and recovery"].exists)
        XCTAssertFalse(settings.staticTexts.matching(NSPredicate(format: "value CONTAINS[c] %@", "Dodo")).firstMatch.exists)
        app.activate()
        settings.buttons["settings.nav.license-settings"].click()
        XCTAssertTrue(app.buttons["license.enter"].waitForExistence(timeout: 5))
    }
}
