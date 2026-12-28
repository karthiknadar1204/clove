import AppKit
import XCTest

@MainActor
final class PrivateUpgradeUITests: MorrowUITestCase {
    private let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        .deletingLastPathComponent().appendingPathComponent("build/phase11")
    private var installedURL: URL { root.appendingPathComponent("installed/Morrow.app") }
    private let bundleIdentifier = "com.karthiknadar.clove"

    private func stagedApp() throws -> XCUIApplication {
        let flag = root.appendingPathComponent("run-private-upgrade")
        try XCTSkipUnless(FileManager.default.fileExists(atPath: flag.path), "Requires a staged private build and an isolated signed feed.")
        try XCTSkipUnless(NSRunningApplication.runningApplications(withBundleIdentifier: bundleIdentifier).isEmpty,
                          "Quit the regular Morrow app before running the isolated upgrade.")
        XCTAssertEqual(installedURL.resolvingSymlinksInPath().path, installedURL.standardizedFileURL.path)
        let bundle = try XCTUnwrap(Bundle(url: installedURL))
        XCTAssertEqual(bundle.bundleIdentifier, bundleIdentifier)
        XCTAssertEqual(bundle.object(forInfoDictionaryKey: "CFBundleVersion") as? String, "2")
        let feed = try XCTUnwrap(bundle.object(forInfoDictionaryKey: "SUFeedURL") as? String)
        let port = try XCTUnwrap(URL(string: feed)?.port)
        XCTAssertTrue((1024...65535).contains(port))
        XCTAssertEqual(feed, "http://127.0.0.1:\(port)/appcast.xml")
        return XCUIApplication(url: installedURL)
    }

    private func openSettings(_ app: XCUIApplication) {
        app.activate()
        if app.buttons["settings.nav.update"].exists { return }
        app.openMorrowPopover()
        let settings = app.buttons["shell.settings"]
        XCTAssertTrue(settings.waitForExistence(timeout: 5))
        settings.click()
    }

    private func accountState(_ app: XCUIApplication) -> [String: String] {
        let license = app.buttons["settings.nav.license-settings"]
        XCTAssertTrue(license.waitForExistence(timeout: 8))
        license.click()
        XCTAssertTrue(app.buttons["license.deactivate-request"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.staticTexts["Active"].waitForExistence(timeout: 8))
        app.buttons["settings.nav.accounts"].click()
        let connections = app.staticTexts.matching(NSPredicate(format: "identifier BEGINSWITH %@", "provider.health."))
        XCTAssertTrue(connections.firstMatch.waitForExistence(timeout: 8))
        let states = connections.allElementsBoundByIndex.reduce(into: [String: String]()) { states, field in
            states[field.identifier] = field.value as? String
        }
        XCTAssertTrue(states.values.contains { $0.hasPrefix("Connected") })
        return states
    }

    private func press(_ title: String, in app: XCUIApplication) {
        let button = app.buttons[title]
        XCTAssertTrue(button.waitForExistence(timeout: 15), title)
        if !button.isHittable { app.activate() }
        XCTAssertTrue(button.wait(for: \.isEnabled, toEqual: true, timeout: 5), title)
        XCTAssertTrue(button.wait(for: \.isHittable, toEqual: true, timeout: 5), title)
        button.click()
    }

    private func reject(_ description: String, in app: XCUIApplication) {
        let message = app.staticTexts.matching(NSPredicate(format: "value CONTAINS %@", description)).firstMatch
        XCTAssertTrue(message.waitForExistence(timeout: 20), description)
        app.activate()
        press("Cancel Update", in: app)
        XCTAssertTrue(message.waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Version 0.1.1 (2)"].waitForExistence(timeout: 5))
    }

    func testPrivateSignedUpgrade() throws {
        let app = try stagedApp()
        app.launch()
        openSettings(app)
        let original = accountState(app)
        press("settings.nav.update", in: app)
        press("updates.check", in: app)
        reject("feed is improperly signed", in: app)
        press("updates.check", in: app)
        press("Install Update", in: app)
        reject("update is improperly signed", in: app)
        press("updates.check", in: app)
        press("Install Update", in: app)
        press("Install and Relaunch", in: app)
        XCTAssertTrue(app.wait(for: .notRunning, timeout: 20))
        let updated = XCUIApplication(url: installedURL)
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate { observed, _ in
            guard let application = observed as? XCUIApplication else { return false }
            return MainActor.assumeIsolated { application.state.rawValue >= XCUIApplication.State.runningBackground.rawValue }
        }, object: updated)
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 25), .completed)
        openSettings(updated)
        XCTAssertTrue(original == accountState(updated))
        press("settings.nav.update", in: updated)
        XCTAssertTrue(updated.staticTexts["Version 0.2.0 (3)"].waitForExistence(timeout: 5))
        XCTAssertTrue(updated.staticTexts["updates.unavailable"].exists)
    }
}
