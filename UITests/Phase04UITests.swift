import XCTest
import CryptoKit

@MainActor
final class Phase04UITests: MorrowUITestCase {
    private func directory() -> URL { FileManager.default.temporaryDirectory.appendingPathComponent("clove-phase04-ui-" + UUID().uuidString) }
    private func app(_ data: URL, extras: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["--license-unlocked-fixture", "--ui-testing", "--local-test-backend", "--skip-onboarding", "--data-directory", data.path, "--meeting-flow-fixtures", "--fixed-test-anchor", "--appearance", "Light", "--presentation-report", data.appendingPathComponent("presentation.json").path] + extras
        app.launch(); app.activate(); return app
    }
    private func clean(_ app: XCUIApplication, _ data: URL) {
        app.terminate(); try? FileManager.default.removeItem(at: data)
        let suffix = SHA256.hash(data: Data(data.path.utf8)).map { String(format: "%02x", $0) }.joined()
        UserDefaults.standard.removePersistentDomain(forName: "com.karthiknadar.clove.test." + suffix)
    }
    private func enter(_ text: String, _ field: XCUIElement) {
        XCTAssertTrue(field.waitForExistence(timeout: 5)); field.click(); field.typeKey("a", modifierFlags: .command)
        for key in text { field.typeKey(String(key), modifierFlags: []) }
    }
    private func capture(_ element: XCUIElement, _ name: String) {
        let attachment = XCTAttachment(screenshot: element.screenshot()); attachment.name = name; attachment.lifetime = .keepAlways; add(attachment)
    }
    private func eventChoices(_ app: XCUIApplication) {
        app.activate()
        app.typeKey("f", modifierFlags: .command)
        enter("TEST Same title", app.textFields["search.query"])
        let event = app.buttons.matching(NSPredicate(format: "label == %@", "TEST Same title")).firstMatch
        XCTAssertTrue(event.waitForExistence(timeout: 6)); event.click()
        XCTAssertTrue(app.buttons["event.open-links"].waitForExistence(timeout: 5)); app.buttons["event.open-links"].click()
        XCTAssertTrue(app.buttons["choice.open"].waitForExistence(timeout: 5))
    }

    func testMultipleLinksChooseAndRememberAcrossRestart() {
        let data = directory(); let app = app(data); defer { clean(app, data) }
        eventChoices(app)
        let alternate = app.buttons["choice.https://meet.google.com/alternate-test-call"]
        XCTAssertTrue(alternate.exists); alternate.click()
        capture(app.descendants(matching: .popover).firstMatch, "phase04-link-choices")
        app.buttons["choice.open"].click()
        XCTAssertTrue(app.staticTexts["opening.result"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["Joined"].exists)
        capture(app.descendants(matching: .popover).firstMatch, "phase04-opened")
        app.terminate(); app.launch(); app.activate(); eventChoices(app)
        XCTAssertEqual(app.buttons["choice.https://meet.google.com/alternate-test-call"].value as? String, "Selected")
    }

    func testOpeningFailureOffersExplicitFallbackAndCopy() {
        let data = directory(); let app = app(data, extras: ["--destination-missing", "--routing-settings"]); defer { clean(app, data) }
        XCTAssertTrue(app.buttons["routing.default"].waitForExistence(timeout: 8))
        app.buttons["routing.default"].click(); app.buttons["Chrome · TEST Work"].click()
        app.buttons["routing.save"].click()
        eventChoices(app); app.buttons["choice.open"].click()
        XCTAssertTrue(app.staticTexts["opening.error"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["opening.result"].exists)
        XCTAssertTrue(app.buttons["opening.copy"].exists && app.buttons["opening.fallback"].exists)
        capture(app.descendants(matching: .popover).firstMatch, "phase04-fallback")
        app.buttons["opening.fallback"].click()
        XCTAssertTrue(app.staticTexts["opening.result"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["opening.error"].exists)
        capture(app.descendants(matching: .popover).firstMatch, "phase04-fallback-opened")
    }

    func testOrdinaryLinkUsesOpenAndInvalidRuleDoesNotSave() {
        let data = directory(); let app = app(data); defer { clean(app, data) }
        eventChoices(app); app.buttons["choice.https://example.com/meeting-notes"].click()
        XCTAssertEqual(app.buttons["choice.open"].label, "Open link")
        app.buttons["opening.back"].click(); app.buttons["shell.settings"].click(); app.buttons["Meet link rules"].click()
        enter("Not a Meet host", app.textFields["rule.label"]); enter("https://evil.example", app.textFields["rule.path"])
        app.buttons["rule.save"].click()
        XCTAssertTrue(app.staticTexts["routing.error"].waitForExistence(timeout: 5))
        enter("Work calls", app.textFields["rule.label"]); enter("/", app.textFields["rule.path"])
        app.buttons["rule.save"].click()
        XCTAssertTrue(app.staticTexts["Work calls"].waitForExistence(timeout: 5))
        capture(app.windows["window.settings"], "phase04-link-rules")
        app.typeKey("f", modifierFlags: .command)
        XCTAssertTrue(app.textFields["search.query"].waitForExistence(timeout: 5))
        app.typeKey("a", modifierFlags: .command)
        for key in "TEST Future" { app.typeKey(String(key), modifierFlags: []) }
        let presentation = (try? String(contentsOf: data.appendingPathComponent("presentation.json"), encoding: .utf8)) ?? "No presentation report"
        XCTAssertEqual(app.textFields["search.query"].value as? String, "TEST Future", presentation)
        capture(app.descendants(matching: .popover).firstMatch, "phase04-search-return")
    }

    func testShortcutSetupCanBeCanceledWithoutAssigningKeys() {
        let data = directory()
        let app = app(data, extras: ["--shortcut-settings"])
        defer { clean(app, data) }
        let settings = app.windows["window.settings"]
        let setup = settings.buttons["shortcut.record.openMenu"]
        let cancel = settings.buttons["shortcut.cancel"]
        XCTAssertTrue(setup.waitForExistence(timeout: 8))
        XCTAssertTrue(setup.label.contains("Set shortcut"))
        setup.click()
        XCTAssertTrue(settings.staticTexts["shortcut.instructions"].waitForExistence(timeout: 5))
        capture(settings, "phase04-shortcut-setup")
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(setup.waitForExistence(timeout: 5))
        XCTAssertFalse(cancel.exists)
        setup.click()
        cancel.click()
        XCTAssertTrue(setup.waitForExistence(timeout: 5))
        setup.click()
        settings.buttons["settings.nav.general"].click()
        settings.buttons["settings.nav.shortcuts"].click()
        XCTAssertTrue(setup.waitForExistence(timeout: 5))
        XCTAssertFalse(cancel.exists)
        setup.click()
        app.typeKey("m", modifierFlags: [.command, .control, .option])
        XCTAssertTrue(settings.buttons["shortcut.save"].waitForExistence(timeout: 5))
        settings.buttons["shortcut.discard"].click()
        XCTAssertTrue(setup.waitForExistence(timeout: 5))
        XCTAssertFalse(settings.buttons["shortcut.remove.openMenu"].exists)
        XCTAssertFalse(settings.buttons["shortcut.save"].exists)
    }

    func testShortcutConflictRetainsWorkingGlobalShortcut() {
        let data = directory(); let app = app(data, extras: ["--shortcut-settings"]); defer { clean(app, data) }
        XCTAssertTrue(app.buttons["shortcut.record.openMenu"].waitForExistence(timeout: 8))
        app.buttons["shortcut.record.openMenu"].click()
        app.typeKey("m", modifierFlags: [.command, .control, .option])
        XCTAssertTrue(app.buttons["shortcut.save"].waitForExistence(timeout: 5)); app.buttons["shortcut.save"].click()
        XCTAssertTrue(app.buttons["shortcut.record.openMenu"].label.contains("Change shortcut"))
        capture(app.windows["window.settings"], "phase04-shortcuts")
        app.buttons["shortcut.record.nextMeet"].click()
        app.typeKey("m", modifierFlags: [.command, .control, .option])
        XCTAssertTrue(app.buttons["shortcut.save"].waitForExistence(timeout: 5)); app.buttons["shortcut.save"].click()
        XCTAssertTrue(app.buttons["shortcut.keep"].waitForExistence(timeout: 5))
        capture(app.descendants(matching: .popover).firstMatch, "phase04-shortcut-conflict")
        app.buttons["shortcut.keep"].click()
        app.typeKey("m", modifierFlags: [.command, .control, .option])
        XCTAssertTrue(app.buttons["tab.meetings"].waitForExistence(timeout: 5))
        app.buttons["shell.close"].click()
        app.terminate(); app.launch(); app.activate()
        XCTAssertTrue(app.buttons["shortcut.remove.openMenu"].waitForExistence(timeout: 8))
    }

    func testBrowserPreferencePersistsAndRecordingCancelsWithoutLosingDraft() {
        let data = directory(); let app = app(data, extras: ["--routing-settings"]); defer { clean(app, data) }
        let picker = app.buttons["routing.default"]
        XCTAssertTrue(picker.waitForExistence(timeout: 8)); picker.click(); app.buttons["Safari · current session"].click()
        app.buttons["routing.save"].click()
        capture(app.windows["window.settings"], "phase04-routing")
        app.terminate(); app.launch(); app.activate()
        XCTAssertTrue(picker.waitForExistence(timeout: 8)); XCTAssertTrue((picker.value as? String ?? "").contains("Safari"))
        app.buttons["Shortcuts"].click()
        app.buttons["shortcut.record.nextMeet"].click()
        XCTAssertTrue(app.buttons["shortcut.cancel"].waitForExistence(timeout: 5)); app.buttons["shortcut.cancel"].click()
        XCTAssertFalse(app.buttons["shortcut.save"].exists)
        app.openMorrowPopover(); app.buttons["tab.rooms"].click(); app.buttons["room.add"].click()
        enter("Retained draft", app.textFields["room.name"]); enter("https://meet.google.com/draft-test-call", app.textFields["room.url"])
        app.buttons["shell.close"].click(); app.openMorrowPopover(); app.buttons["tab.rooms"].click(); app.buttons["room.add"].click()
        XCTAssertEqual(app.textFields["room.name"].value as? String, "Retained draft")
        capture(app.descendants(matching: .popover).firstMatch, "phase04-retained-draft")
    }
}
