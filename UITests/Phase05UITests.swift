import XCTest
import CryptoKit

@MainActor
final class Phase05UITests: MorrowUITestCase {
    private var data: URL!
    private var app: XCUIApplication!
    override func setUpWithError() throws {
        try super.setUpWithError()
        data = FileManager.default.temporaryDirectory.appendingPathComponent("clove-phase05-ui-" + UUID().uuidString)
        app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "--local-test-backend", "--provider-test-backend", "--calendar-denied", "--skip-onboarding", "--license-test-backend", "--data-directory", data.path, "--appearance", "Light", "--license-setup", "--presentation-report", data.appendingPathComponent("presentation.json").path]
        app.launch(); app.activate()
        app.openMorrowPopover()
    }
    override func tearDownWithError() throws {
        app.terminate(); try? FileManager.default.removeItem(at: data)
        let suffix = SHA256.hash(data: Data(data.path.utf8)).map { String(format: "%02x", $0) }.joined()
        UserDefaults.standard.removePersistentDomain(forName: "com.karthiknadar.clove.test." + suffix)
        try super.tearDownWithError()
    }
    private func capture(_ name: String) {
        let popover = app.descendants(matching: .popover).firstMatch
        XCTAssertTrue(popover.exists); XCTAssertLessThanOrEqual(popover.scrollViews.firstMatch.frame.width, 434)
        let shot = XCTAttachment(screenshot: popover.screenshot()); shot.name = name; shot.lifetime = .keepAlways; add(shot)
    }
    private func enter(_ value: String, into field: XCUIElement) {
        XCTAssertTrue(field.waitForExistence(timeout: 5)); field.click(); field.typeKey("a", modifierFlags: .command)
        for character in value { field.typeKey(String(character), modifierFlags: []) }
    }
    private func activate(_ key: String) {
        let popover = app.descendants(matching: .popover).firstMatch
        XCTAssertTrue(popover.buttons["license.enter"].waitForExistence(timeout: 6)); popover.buttons["license.enter"].click()
        let input = popover.secureTextFields["license.key-input"]
        XCTAssertTrue(input.waitForExistence(timeout: 5)); input.click(); input.typeKey("a", modifierFlags: .command)
        for character in key { input.typeKey(String(character), modifierFlags: []) }
        popover.buttons["license.activate"].click()
    }
    func testPurchaseCheckoutCancelAndFailureStayCompact() {
        XCTAssertTrue(app.buttons["license.buy"].waitForExistence(timeout: 6)); capture("phase05-purchase")
        for name in ["license.privacy", "license.terms", "license.support"] {
            let link = app.descendants(matching: .any)[name]
            XCTAssertTrue(link.exists, name)
            XCTAssertTrue(link.isEnabled, name)
        }
        app.buttons["license.buy"].click()
        XCTAssertTrue(app.buttons["I canceled checkout"].waitForExistence(timeout: 5)); capture("phase05-checkout-pending")
        app.buttons["I canceled checkout"].click()
        XCTAssertTrue(app.staticTexts["No rush. Your data is here."].exists)
        app.buttons["Open test checkout"].click(); app.buttons["Checkout failed"].click()
        XCTAssertTrue(app.staticTexts["Let’s try checkout again."].exists)
        capture("phase05-checkout-failed")
    }
    func testValidKeyUnlocksAndDeactivationLocksWithoutDeletingSavedData() {
        activate("fixture-valid")
        XCTAssertTrue(app.buttons["license.continue"].waitForExistence(timeout: 6)); capture("phase05-active")
        app.buttons["license.continue"].click()
        XCTAssertTrue(app.buttons["tab.rooms"].waitForExistence(timeout: 5)); app.buttons["tab.rooms"].click()
        app.buttons["room.add"].click()
        enter("License preservation room", into: app.textFields["room.name"])
        enter("https://meet.google.com/test-room", into: app.textFields["room.url"])
        app.buttons["room.save"].click()
        XCTAssertTrue(app.buttons["License preservation room"].waitForExistence(timeout: 5))
        app.buttons["shell.settings"].click(); app.buttons["settings.nav.license-settings"].click()
        XCTAssertTrue(app.buttons["license.deactivate-request"].waitForExistence(timeout: 5)); app.buttons["license.deactivate-request"].click()
        XCTAssertTrue(app.buttons["license.deactivate-confirm"].waitForExistence(timeout: 5)); capture("phase05-deactivate")
        app.buttons["license.deactivate-confirm"].click()
        XCTAssertTrue(app.buttons["license.buy"].waitForExistence(timeout: 5))
        XCTAssertTrue(FileManager.default.fileExists(atPath: data.appendingPathComponent("morrow.sqlite").path))
        activate("fixture-valid")
        XCTAssertTrue(app.buttons["license.continue"].waitForExistence(timeout: 5)); app.buttons["license.continue"].click()
        app.buttons["tab.rooms"].click()
        XCTAssertTrue(app.buttons["License preservation room"].waitForExistence(timeout: 5))
        app.buttons["shell.settings"].click(); app.buttons["settings.nav.license-settings"].click()
        app.buttons["license.deactivate-request"].click(); app.buttons["license.deactivate-confirm"].click()
        XCTAssertTrue(app.buttons["license.buy"].waitForExistence(timeout: 5))
        app.typeKey("2", modifierFlags: .command)
        XCTAssertTrue(app.buttons["license.buy"].exists)
    }
    func testInvalidKeyAndTwoMacLimitOfferRecovery() {
        activate("fixture-invalid")
        XCTAssertTrue(app.staticTexts["This key needs attention."].waitForExistence(timeout: 5)); capture("phase05-invalid")
        activate("fixture-limit")
        XCTAssertTrue(app.staticTexts["Two Macs, already at home."].waitForExistence(timeout: 5)); capture("phase05-limit")
        app.buttons["license.recover"].click()
        XCTAssertTrue(app.staticTexts["Find your way back."].exists); capture("phase05-restore")
    }
    func testUnknownActivationCannotBlindlyRepeatAndRecoveryRequiresConfirmation() {
        activate("fixture-timeout")
        XCTAssertTrue(app.staticTexts["Let’s recover this activation."].waitForExistence(timeout: 5)); capture("phase05-unknown")
        XCTAssertFalse(app.buttons["license.enter"].exists)
        XCTAssertFalse(app.buttons["license.continue"].exists)
        app.buttons["license.recover"].click()
        XCTAssertFalse(app.buttons["Clear recovered attempt"].isEnabled)
        app.checkBoxes["The merchant confirmed recovery in Dodo"].click()
        app.buttons["Clear recovered attempt"].click()
        XCTAssertTrue(app.secureTextFields["license.key-input"].waitForExistence(timeout: 5))
    }
    func testOfflineCheckKeepsFixedGraceAndShowsItsDeadline() {
        app.terminate(); app.launchArguments.append("--license-validation-offline"); app.launch(); app.activate(); app.openMorrowPopover()
        activate("fixture-valid")
        XCTAssertTrue(app.buttons["license.continue"].waitForExistence(timeout: 5)); app.buttons["License settings"].click()
        XCTAssertTrue(app.buttons["license.verify"].waitForExistence(timeout: 5)); app.buttons["license.verify"].click()
        XCTAssertTrue(app.staticTexts["A little room to work offline."].waitForExistence(timeout: 5))
        capture("phase05-offline")
    }
    func testRevocationDisablesAccessAfterAnOnlineCheck() {
        app.terminate(); app.launchArguments.append("--license-validation-revoked"); app.launch(); app.activate(); app.openMorrowPopover()
        activate("fixture-valid")
        XCTAssertTrue(app.buttons["license.continue"].waitForExistence(timeout: 5)); app.buttons["License settings"].click()
        XCTAssertTrue(app.buttons["license.verify"].waitForExistence(timeout: 5)); app.buttons["license.verify"].click()
        XCTAssertTrue(app.staticTexts["This key needs attention."].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["license.continue"].exists)
        capture("phase05-revoked")
    }
    func testUncertainDeactivationKeepsRecoveryUntilMerchantConfirmation() {
        app.terminate(); app.launchArguments.append("--license-deactivation-timeout"); app.launch(); app.activate(); app.openMorrowPopover()
        activate("fixture-valid")
        XCTAssertTrue(app.buttons["license.continue"].waitForExistence(timeout: 5)); app.buttons["License settings"].click()
        XCTAssertTrue(app.buttons["license.deactivate-request"].waitForExistence(timeout: 5)); app.buttons["license.deactivate-request"].click()
        app.buttons["license.deactivate-confirm"].click()
        XCTAssertTrue(app.staticTexts["Waiting for a clear answer."].waitForExistence(timeout: 5))
        let popover = app.descendants(matching: .popover).firstMatch
        popover.buttons["license.retry"].click()
        XCTAssertTrue(app.staticTexts["Waiting for a clear answer."].waitForExistence(timeout: 5))
        XCTAssertFalse(popover.buttons["license.continue"].exists)
        capture("phase05-deactivation-unknown")
        popover.buttons["license.recover"].click()
        XCTAssertFalse(popover.buttons["Clear recovered attempt"].isEnabled)
        popover.checkBoxes["The merchant confirmed recovery in Dodo"].click()
        popover.buttons["Clear recovered attempt"].click()
        XCTAssertTrue(popover.secureTextFields["license.key-input"].waitForExistence(timeout: 5))
    }
    func testUnlicensedNavigationDoesNotOpenPaidCalendarOrSavedLinks() {
        XCTAssertTrue(app.buttons["license.buy"].waitForExistence(timeout: 5))
        app.typeKey("3", modifierFlags: .command)
        XCTAssertTrue(app.buttons["license.buy"].exists)
        XCTAssertFalse(app.buttons["room.add"].exists)
        capture("phase05-gated")
    }
}
