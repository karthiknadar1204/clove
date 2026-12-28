import XCTest
import CryptoKit

@MainActor
final class Phase02UITests: MorrowUITestCase {
    private func directory() throws -> URL {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("clove-phase02-ui-" + UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }
    private func clean(_ directory: URL) {
        XCUIApplication().terminate()
        try? FileManager.default.removeItem(at: directory)
        let suffix = SHA256.hash(data: Data(directory.path.utf8)).map { String(format: "%02x", $0) }.joined()
        UserDefaults.standard.removePersistentDomain(forName: "com.karthiknadar.clove.test." + suffix)
    }
    private func application(directory: URL, extras: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["--license-unlocked-fixture", "--ui-testing", "--local-test-backend", "--data-directory", directory.path, "--appearance", "Light"] + extras
        return app
    }
    private func enter(_ text: String, into field: XCUIElement) {
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.click(); field.typeKey("a", modifierFlags: .command)
        for key in text { field.typeKey(String(key), modifierFlags: []) }
    }
    private func waitValue(_ value: String, element: XCUIElement) {
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", value), object: element)], timeout: 8), .completed)
    }

    private func capture(_ element: XCUIElement, name: String) {
        let attachment = XCTAttachment(screenshot: element.screenshot())
        attachment.name = name; attachment.lifetime = .keepAlways; add(attachment)
    }

    func testEventKitReportExitsAndExcludesCachedGoogleSources() throws {
        let data = try directory()
        defer { clean(data) }
        let products = Bundle.main.bundleURL.deletingLastPathComponent()
        let executable = try XCTUnwrap(Bundle(url: products.appendingPathComponent("Morrow.app"))?.executableURL)
        for denied in [false, true] {
            let output = data.appendingPathComponent(denied ? "denied.json" : "granted.json")
            let app = application(directory: data, extras: ["--google-test-backend", "--skip-onboarding", "--eventkit-report", output.path])
            let process = Process()
            process.executableURL = executable
            process.arguments = app.launchArguments + (denied ? ["--calendar-denied"] : [])
            process.environment = ProcessInfo.processInfo.environment.filter { ["HOME", "PATH", "TMPDIR", "USER"].contains($0.key) }
            let finished = expectation(description: "EventKit probe completed")
            process.terminationHandler = { _ in finished.fulfill() }
            try process.run()
            guard XCTWaiter.wait(for: [finished], timeout: 15) == .completed else {
                if process.isRunning { process.terminate() }
                return XCTFail("The EventKit report did not exit within 15 seconds.")
            }
            XCTAssertEqual(process.terminationStatus, 0)
            let report = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: output)) as? [String: Any])
            XCTAssertEqual(report["backend"] as? String, "controlled_test_backend")
            XCTAssertEqual(report["native_read_completed"] as? Bool, false)
            XCTAssertEqual(report["permission"] as? String, denied ? "denied" : "fullAccess")
            XCTAssertEqual(report["source_count"] as? Int, denied ? 0 : 2)
            XCTAssertEqual(report["calendar_count"] as? Int, denied ? 0 : 2)
            XCTAssertEqual(report["occurrence_count"] as? Int, denied ? 0 : 6)
        }
    }

    func testDiagnosticsExcludeDisconnectedGoogleAccountAndDeniedAppleCalendars() throws {
        let data = try directory()
        defer { clean(data) }
        let app = application(directory: data, extras: ["--google-test-backend", "--calendar-denied", "--skip-onboarding",
                                                        "-attention.statusMode", "iconOnly"])
        app.launch()
        app.openMorrowSettings("accounts")
        let window = app.windows["window.settings"]
        let remaining = window.buttons["provider.disconnect.two@example.test"]
        XCTAssertTrue(remaining.waitForExistence(timeout: 10))
        window.buttons["provider.disconnect.one@example.test"].click()
        let confirm = app.buttons["provider.disconnect-local"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        confirm.click()
        XCTAssertTrue(remaining.waitForExistence(timeout: 5))
        waitValue("Disconnected · information kept", element: window.staticTexts["provider.health.one@example.test"])
        app.openMorrowSettings("diagnostics")
        let preview = window.buttons["diagnostics.preview"]
        XCTAssertTrue(preview.waitForExistence(timeout: 5))
        preview.click()
        waitValue("Expanded", element: preview)
        let report = window.descendants(matching: .any)["diagnostics.report"].firstMatch
        XCTAssertTrue(report.waitForExistence(timeout: 5))
        let text = report.value as? String ?? report.label
        XCTAssertTrue(text.contains("app_version"))
        XCTAssertEqual(text.ranges(of: "Google Calendar").count, 1)
        XCTAssertFalse(text.contains("EventKit"))
        XCTAssertFalse(text.contains("example.test"))
        preview.click()
        waitValue("Collapsed", element: preview)
        XCTAssertFalse(report.exists)
    }

    func testSavedLinksCreateRestartEditDeleteWithCalendarDenied() throws {
        let data = try directory(); defer { clean(data) }
        let app = application(directory: data, extras: ["--calendar-denied", "--skip-onboarding"])
        func restartInSavedLinks() {
            app.terminate()
            app.launch()
            app.activate()
            XCTAssertTrue(app.buttons["tab.rooms"].waitForExistence(timeout: 8))
            app.buttons["tab.rooms"].click()
        }
        app.launchAnchoredPopover(pinned: true)
        app.buttons["tab.rooms"].click(); app.buttons["room.add"].click()
        XCTAssertFalse(app.windows["window.editor"].exists, "Saving a link stays inside the menu-bar popover")
        enter("Standup", into: app.textFields["room.name"])
        enter("https://meet.google.com/test-room", into: app.textFields["room.url"])
        capture(app.descendants(matching: .popover).firstMatch, name: "phase02-local-room-editor")
        app.buttons["room.save"].click()
        XCTAssertTrue(app.buttons["Standup"].waitForExistence(timeout: 5))
        restartInSavedLinks()
        XCTAssertTrue(app.buttons["Standup"].waitForExistence(timeout: 5))
        app.buttons["Standup"].click(); enter("Team room", into: app.textFields["room.name"])
        app.buttons["room.save"].click()
        XCTAssertTrue(app.buttons["Team room"].waitForExistence(timeout: 5))
        app.buttons["Team room"].click(); app.buttons["room.delete"].click()
        app.buttons["room.confirm-delete"].click()
        waitValue("0 links", element: app.staticTexts["rooms.count"])
        restartInSavedLinks()
        waitValue("0 links", element: app.staticTexts["rooms.count"])
    }

    func testOnboardingExplanationPrecedesControlledPermissionFlow() throws {
        let data = try directory(); defer { clean(data) }
        let app = application(directory: data, extras: ["--calendar-undetermined"])
        app.launchAnchoredPopover(pinned: true)
        app.buttons["onboarding.start"].click()
        app.buttons["Use Apple Calendar"].click()
        XCTAssertTrue(app.buttons["calendar.request-access"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.buttons["calendar.request-access"].label, "Continue")
        let disclosure = NSPredicate(format: "value CONTAINS %@ AND value CONTAINS %@", "All readable calendars start selected", "event copies on this Mac")
        XCTAssertTrue(app.staticTexts.matching(disclosure).firstMatch.exists)
        XCTAssertFalse(app.buttons["Continue with saved links"].exists)
        XCTAssertFalse(app.buttons["shell.close"].exists)
        XCTAssertFalse(app.buttons["shell.settings"].exists)
        XCTAssertFalse(app.checkBoxes["calendar.selected.controlled/a:calendar-a"].exists)
        capture(app.descendants(matching: .popover).firstMatch, name: "phase02-calendar-explanation")
        app.buttons["calendar.request-access"].click()
        let selected = app.checkBoxes["calendar.selected.controlled/a:calendar-a"]
        XCTAssertTrue(selected.waitForExistence(timeout: 8))
        capture(app.descendants(matching: .popover).firstMatch, name: "phase02-calendar-selection")
        app.buttons["Continue"].click(); app.buttons["Open my agenda"].click(); app.openMorrowPopover()
        XCTAssertTrue(app.staticTexts["development.fixture-label"].exists, "Controlled consent must never be presented as a real EventKit permission result")
    }

    func testSourceFailureRetainsCacheAndTitlePrivacyPersists() throws {
        let data = try directory(); defer { clean(data) }
        let app = application(directory: data, extras: ["--skip-onboarding"])
        app.launchAnchoredPopover(pinned: true)
        app.buttons["agenda.search"].click()
        enter("TEST Future", into: app.textFields["search.query"])
        XCTAssertTrue(app.buttons["TEST Future meeting"].waitForExistence(timeout: 5))
        app.buttons["search.back"].click()
        app.openMorrowSettings("appearance")
        app.checkBoxes["settings.private-titles"].click()
        app.windows["window.settings"].buttons[XCUIIdentifierCloseWindow].click()
        app.terminate()
        app.launchArguments.append("--source-fails")
        app.launch(); app.activate()
        let privateTitle = app.staticTexts["agenda.next-title"]
        XCTAssertTrue(privateTitle.waitForExistence(timeout: 5))
        XCTAssertEqual(privateTitle.value as? String, "Your next meeting")
        XCTAssertFalse(app.buttons["TEST Same title"].exists)
        XCTAssertTrue(app.descendants(matching: .any)["agenda.stale"].waitForExistence(timeout: 8))
        app.openMorrowSettings("calendar-settings")
        let selected = app.checkBoxes["calendar.selected.controlled/a:calendar-a"]
        XCTAssertTrue(selected.waitForExistence(timeout: 5)); selected.click()
        app.terminate(); app.launch(); app.activate()
        app.openMorrowSettings("calendar-settings")
        let restoredSelection = app.checkBoxes["calendar.selected.controlled/a:calendar-a"]
        XCTAssertTrue(restoredSelection.waitForExistence(timeout: 5))
        let restoredValue = restoredSelection.value
        XCTAssertTrue((restoredValue as? Int) == 0 || (restoredValue as? String) == "0")
        capture(app.windows["window.settings"], name: "phase02-calendar-visibility")
    }

    func testCorruptionShowsRecoveryWithoutResettingTheFile() throws {
        let data = try directory(); defer { clean(data) }
        let file = data.appendingPathComponent("morrow.sqlite")
        let original = Data("deliberately corrupt test database".utf8); try original.write(to: file)
        let app = application(directory: data, extras: ["--skip-onboarding"])
        app.launchAnchoredPopover(pinned: true)
        XCTAssertTrue(app.buttons["Retry opening local data"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Show local data files"].exists)
        app.typeKey("q", modifierFlags: .command)
        XCTAssertTrue(app.wait(for: .notRunning, timeout: 10))
        XCTAssertEqual(try Data(contentsOf: file), original)
    }

    private func fixtureSQL(_ statement: String, in directory: URL) throws -> String {
        let process = Process()
        let output = Pipe()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/sqlite3")
        process.arguments = ["-batch", "-bail", directory.appendingPathComponent("morrow.sqlite").path, statement]
        process.standardOutput = output
        try process.run()
        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        XCTAssertEqual(process.terminationStatus, 0)
        return String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func testUnreadableDraftsSurviveQuitAndRetryRestoresWorkspaces() throws {
        let data = try directory()
        defer { clean(data) }
        let app = application(directory: data, extras: ["--skip-onboarding", "--google-test-backend", "--calendar-denied"])
        app.launchAnchoredPopover(pinned: true)
        XCTAssertTrue(app.buttons["agenda.search"].waitForExistence(timeout: 8))
        app.typeKey("q", modifierFlags: .command)
        guard app.wait(for: .notRunning, timeout: 15) else { return XCTFail("Initial quit failed") }

        let select = "SELECT payload FROM drafts WHERE id='scheduling-v1'"
        let damage = """
            CREATE TABLE saved_fixture AS \(select);
            UPDATE drafts SET payload='unreadable' WHERE id='scheduling-v1';
            SELECT changes();
            """
        XCTAssertEqual(try fixtureSQL(damage, in: data), "1")
        app.launch()
        app.activate()
        let retry = app.buttons["Retry opening local data"]
        XCTAssertTrue(retry.waitForExistence(timeout: 10))
        app.typeKey("q", modifierFlags: .command)
        guard app.wait(for: .notRunning, timeout: 10) else { return XCTFail("Recovery quit failed") }
        XCTAssertEqual(try fixtureSQL(select, in: data), "unreadable")

        let restore = """
            UPDATE drafts SET payload=(SELECT payload FROM saved_fixture) WHERE id='scheduling-v1';
            INSERT INTO google_operations VALUES ('fixture', 'test', 'unreadable');
            SELECT changes();
            """
        XCTAssertEqual(try fixtureSQL(restore, in: data), "1")
        app.launch()
        app.activate()
        XCTAssertTrue(retry.waitForExistence(timeout: 10))
        XCTAssertEqual(try fixtureSQL("DELETE FROM google_operations WHERE id='fixture'; SELECT changes()", in: data), "1")
        retry.click()
        XCTAssertTrue(app.buttons["agenda.search"].waitForExistence(timeout: 8))
        app.buttons["shell.settings"].click()
        let window = app.windows["window.settings"]
        XCTAssertTrue(window.buttons["settings.nav.accounts"].waitForExistence(timeout: 5))
        window.buttons["settings.nav.accounts"].click()
        XCTAssertTrue(window.buttons["provider.disconnect.two@example.test"].waitForExistence(timeout: 10))
        app.typeKey("q", modifierFlags: .command)
        guard app.wait(for: .notRunning, timeout: 15) else { return XCTFail("Quit after retry failed") }
        let repaired = try fixtureSQL(select, in: data)
        XCTAssertNoThrow(try JSONSerialization.jsonObject(with: Data(repaired.utf8)))
    }

    func testGoogleDraftAndConnectionRecoveryBeforeProviderStartup() throws {
        let data = try directory()
        defer { clean(data) }
        let app = application(directory: data, extras: ["--skip-onboarding", "--google-test-backend", "--calendar-denied"])
        app.launchAnchoredPopover(pinned: true)
        XCTAssertTrue(app.buttons["agenda.search"].waitForExistence(timeout: 8))
        app.typeKey("q", modifierFlags: .command)
        guard app.wait(for: .notRunning, timeout: 15) else { return XCTFail("Initial quit failed") }

        let damageAccount = """
            CREATE TABLE saved_account AS SELECT id, payload FROM provider_connections ORDER BY rowid LIMIT 1;
            UPDATE provider_connections SET payload='unreadable' WHERE id=(SELECT id FROM saved_account);
            SELECT changes();
            """
        XCTAssertEqual(try fixtureSQL(damageAccount, in: data), "1")
        let retry = app.buttons["Retry opening local data"]
        app.launch()
        app.activate()
        XCTAssertTrue(retry.waitForExistence(timeout: 10))
        app.typeKey("q", modifierFlags: .command)
        guard app.wait(for: .notRunning, timeout: 10) else { return XCTFail("Account recovery quit failed") }
        let savedAccount = "SELECT payload FROM provider_connections WHERE id=(SELECT id FROM saved_account)"
        XCTAssertEqual(try fixtureSQL(savedAccount, in: data), "unreadable")

        let damageDraft = """
            UPDATE provider_connections SET payload=(SELECT payload FROM saved_account) WHERE id=(SELECT id FROM saved_account);
            INSERT INTO drafts VALUES ('google-event', 'unreadable', 0);
            SELECT changes();
            """
        XCTAssertEqual(try fixtureSQL(damageDraft, in: data), "1")
        app.launch()
        app.activate()
        XCTAssertTrue(retry.waitForExistence(timeout: 10))
        let repair = """
            UPDATE drafts SET payload=json_object('connectionID', (SELECT id FROM saved_account), 'calendarID', 'primary',
                'title', 'Restored draft', 'start', 946728000, 'end', 946729800, 'timeZoneID', 'UTC',
                'guests', json_array(), 'invitationsConfirmed', json('false'))
            WHERE id='google-event' AND payload='unreadable';
            SELECT changes();
            """
        XCTAssertEqual(try fixtureSQL(repair, in: data), "1")
        retry.click()
        XCTAssertTrue(app.buttons["agenda.search"].waitForExistence(timeout: 8))
        app.buttons["google.start"].click()
        let resume = app.buttons["google.continue-draft"]
        XCTAssertTrue(resume.waitForExistence(timeout: 12))
        resume.click()
        waitValue("Restored draft", element: app.textFields["google.event-title"])
        app.typeKey("q", modifierFlags: .command)
        guard app.wait(for: .notRunning, timeout: 15) else { return XCTFail("Restored draft quit failed") }
        let retained = "SELECT json_extract(payload,'$.title') FROM drafts WHERE id='google-event' AND json_extract(payload,'$.connectionID')=(SELECT id FROM saved_account)"
        XCTAssertEqual(try fixtureSQL(retained, in: data), "Restored draft")
        XCTAssertEqual(try fixtureSQL("SELECT COUNT(*) FROM google_operations", in: data), "0")
    }

    func testSearchDetailsHideRestoreAndMonthNavigation() throws {
        let data = try directory(); defer { clean(data) }
        let app = application(directory: data, extras: ["--skip-onboarding"])
        app.launchAnchoredPopover(pinned: true)
        app.typeKey("f", modifierFlags: .command)
        enter("TEST Future", into: app.textFields["search.query"])
        let result = app.buttons["TEST Future meeting"]
        XCTAssertTrue(result.waitForExistence(timeout: 5)); result.click()
        app.buttons["event.hide"].click(); app.openMorrowPopover()
        app.typeKey("f", modifierFlags: .command)
        XCTAssertFalse(app.buttons["TEST Future meeting"].exists)
        app.buttons["Choose calendars"].click(); app.buttons["Hidden events"].click()
        XCTAssertTrue(app.buttons["Restore"].waitForExistence(timeout: 5)); app.buttons["Restore"].click()
        app.typeKey("f", modifierFlags: .command)
        XCTAssertTrue(app.buttons["TEST Future meeting"].waitForExistence(timeout: 5))
        app.buttons["search.back"].click(); app.buttons["tab.calendar"].click()
        app.buttons["calendar.next"].click(); app.buttons["calendar.previous"].click()
        XCTAssertTrue(app.buttons["calendar.next"].exists)
        capture(app.descendants(matching: .popover).firstMatch, name: "phase02-month-browsing")
    }

}
