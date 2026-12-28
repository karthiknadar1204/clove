import AppKit
import XCTest

@MainActor
final class PrivateUpgradeUITests: MorrowUITestCase {
    private let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        .deletingLastPathComponent().appendingPathComponent("build/phase11")
    private var installedURL: URL { root.appendingPathComponent("installed/Morrow.app") }
    private let bundleIdentifier = "com.karthiknadar.clove"
    private var launched = false

    private enum Scenario: String {
        case upgrade, reinstall, automatic, recovery, incompatible
    }

    private func stagedApp(_ scenario: Scenario) throws -> XCUIApplication {
        let flag = root.appendingPathComponent("run-private-\(scenario.rawValue)")
        try XCTSkipUnless(FileManager.default.fileExists(atPath: flag.path), "Requires a staged private build and an isolated signed feed.")
        try XCTSkipUnless(NSRunningApplication.runningApplications(withBundleIdentifier: bundleIdentifier).isEmpty,
                          "Quit the regular Morrow app before running the isolated upgrade.")
        XCTAssertEqual(installedURL.resolvingSymlinksInPath().path, installedURL.standardizedFileURL.path)
        let info = try Data(contentsOf: installedURL.appendingPathComponent("Contents/Info.plist"))
        let settings = try PropertyListSerialization.propertyList(from: info, format: nil) as? [String: Any]
        XCTAssertEqual(settings?["CFBundleIdentifier"] as? String, bundleIdentifier)
        let feed = try XCTUnwrap(settings?["SUFeedURL"] as? String)
        let app = XCUIApplication(url: installedURL)
        app.launchArguments = ["-AppleLanguages", "(en)", "-SUEnableAutomaticChecks", "NO"]
        if scenario == .reinstall || scenario == .incompatible {
            XCTAssertEqual(settings?["CFBundleVersion"] as? String, "4")
            XCTAssertTrue(feed.isEmpty)
        } else {
            XCTAssertEqual(settings?["CFBundleVersion"] as? String, "3")
            let port = try XCTUnwrap(URL(string: feed)?.port)
            XCTAssertTrue((1024...65535).contains(port))
            XCTAssertEqual(feed, "http://127.0.0.1:\(port)/appcast.xml")
            if scenario == .automatic {
                app.launchArguments = ["-AppleLanguages", "(en)", "-SUEnableAutomaticChecks", "YES", "-SULastCheckTime", ""]
            }
        }
        app.launch()
        launched = true
        XCTAssertNotNil(stagedProcess)
        return app
    }

    private var stagedProcess: NSRunningApplication? {
        NSRunningApplication.runningApplications(withBundleIdentifier: bundleIdentifier).first {
            $0.bundleURL?.resolvingSymlinksInPath().path == installedURL.path && !$0.isTerminated
        }
    }

    override func tearDown() async throws {
        await MainActor.run {
            if launched, stagedProcess != nil {
                let app = XCUIApplication(url: installedURL)
                app.activate()
                app.typeKey("q", modifierFlags: .command)
                XCTAssertTrue(app.wait(for: .notRunning, timeout: 25))
            }
        }
        try await super.tearDown()
    }

    private func openSettings(_ app: XCUIApplication) {
        app.activate()
        if app.buttons["settings.nav.update"].exists { return }
        app.typeKey(",", modifierFlags: .command)
        if app.windows["window.settings"].waitForExistence(timeout: 3) { return }
        app.openMorrowPopover()
        let settings = app.buttons["shell.settings"]
        XCTAssertTrue(settings.waitForExistence(timeout: 5))
        settings.click()
    }

    private func accountState(_ app: XCUIApplication) -> [String: String] {
        let license = app.buttons["settings.nav.license-settings"]
        XCTAssertTrue(license.waitForExistence(timeout: 8))
        press("settings.nav.license-settings", in: app)
        XCTAssertTrue(app.buttons["license.deactivate-request"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.staticTexts["Active"].waitForExistence(timeout: 8))
        press("settings.nav.accounts", in: app)
        let connections = app.staticTexts.matching(NSPredicate(format: "identifier BEGINSWITH %@", "provider.health."))
        XCTAssertTrue(connections.firstMatch.waitForExistence(timeout: 8))
        let states = connections.allElementsBoundByIndex.reduce(into: [String: String]()) { states, field in
            states[field.identifier] = field.value as? String
        }
        XCTAssertTrue(states.values.contains { $0.hasPrefix("Connected") })
        return states
    }

    private func press(_ title: String, in app: XCUIApplication) {
        if title == "updates.check" { app.activate() }
        let button = app.buttons[title]
        if !button.exists { XCTAssertTrue(button.waitForExistence(timeout: 15), title) }
        if !button.isEnabled { XCTAssertTrue(button.wait(for: \.isEnabled, toEqual: true, timeout: 5), title) }
        if !button.isHittable {
            app.activate()
            XCTAssertTrue(button.wait(for: \.isHittable, toEqual: true, timeout: 5), title)
        }
        button.click()
    }

    private func reject(_ description: String, in app: XCUIApplication) {
        let message = app.staticTexts.matching(NSPredicate(format: "value CONTAINS[c] %@ OR label CONTAINS[c] %@ OR title CONTAINS[c] %@", description, description, description)).firstMatch
        XCTAssertTrue(message.waitForExistence(timeout: 20), description)
        XCTAssertTrue(app.buttons["Cancel Update"].waitForExistence(timeout: 4))
        app.typeKey(.return, modifierFlags: [])
        XCTAssertTrue(message.waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Version 0.2.0 (3)"].waitForExistence(timeout: 5))
    }

    private func verifyInstalled(_ app: XCUIApplication) -> [String: String] {
        openSettings(app)
        let state = accountState(app)
        press("settings.nav.update", in: app)
        XCTAssertTrue(app.staticTexts["Version 0.2.1 (4)"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["updates.unavailable"].exists)
        XCTAssertFalse(app.buttons["updates.check"].exists)
        return state
    }

    func testPrivateSignedReinstall() throws {
        _ = try verifyInstalled(stagedApp(.reinstall))
    }

    func testPrivateIncompatibleLicensePreservesActivationOnCancel() throws {
        let app = try stagedApp(.incompatible)
        openSettings(app)
        press("settings.nav.license-settings", in: app)
        let status = app.staticTexts["Wrong product"]
        XCTAssertTrue(status.waitForExistence(timeout: 8))
        press("license.deactivate-request", in: app)
        XCTAssertTrue(app.buttons["license.deactivate-confirm"].waitForExistence(timeout: 5))
        press("Keep this Mac activated", in: app)
        XCTAssertTrue(status.waitForExistence(timeout: 8))
        XCTAssertTrue(app.buttons["license.deactivate-request"].exists)
        XCTAssertFalse(app.buttons["license.deactivate-confirm"].exists)
        press("settings.nav.update", in: app)
        XCTAssertTrue(app.staticTexts["updates.unavailable"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["updates.check"].exists)
    }

    func testPrivateAutomaticCheck() throws {
        let app = try stagedApp(.automatic)
        openSettings(app)
        press("settings.nav.update", in: app)
        XCTAssertTrue(app.staticTexts["Version 0.2.1 available"].waitForExistence(timeout: 20))
        XCTAssertFalse(app.buttons["Install Update"].exists)
        press("updates.check", in: app)
        press("Remind Me Later", in: app)
        XCTAssertTrue(app.staticTexts["Version 0.2.0 (3)"].waitForExistence(timeout: 5))
    }

    func testPrivateUpdateRecovery() throws {
        let app = try stagedApp(.recovery)
        openSettings(app)
        press("settings.nav.update", in: app)
        press("updates.check", in: app)
        reject("feed is improperly signed", in: app)
        XCTAssertTrue(app.staticTexts["updates.recovery"].waitForExistence(timeout: 5))
        press("updates.check", in: app)
        press("Install Update", in: app)
        reject("update is improperly signed", in: app)
        XCTAssertTrue(app.staticTexts["updates.recovery"].waitForExistence(timeout: 5))
        press("updates.check", in: app)
        XCTAssertTrue(app.buttons["Install Update"].waitForExistence(timeout: 8))
        XCTAssertFalse(app.staticTexts["updates.recovery"].exists)
    }

    func testPrivateSignedUpgrade() throws {
        let app = try stagedApp(.upgrade)
        let oldPID = try XCTUnwrap(stagedProcess?.processIdentifier)
        openSettings(app)
        let original = accountState(app)
        press("settings.nav.update", in: app)
        press("updates.check", in: app)
        press("Install Update", in: app)
        press("Install and Relaunch", in: app)
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate { [weak self] _, _ in
            MainActor.assumeIsolated {
                guard let replacement = self?.stagedProcess else { return false }
                return replacement.processIdentifier != oldPID && replacement.isFinishedLaunching
            }
        }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 180), .completed)
        let restored = verifyInstalled(XCUIApplication(url: installedURL))
        XCTAssertTrue(original == restored)
    }
}
