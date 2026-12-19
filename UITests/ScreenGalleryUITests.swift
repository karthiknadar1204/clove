import XCTest

@MainActor
final class ScreenGalleryUITests: MorrowUITestCase {
    func testAllApprovedAndProposedScreensRender() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--fixtures", "--ui-testing", "--gallery", "--appearance", "Light"]
        app.launch()
        let label = app.staticTexts["preview.screen-id"]
        XCTAssertTrue(label.waitForExistence(timeout: 10))
        app.activate()
        let next = app.buttons["preview.next"]
        XCTAssertTrue(next.wait(for: \.isHittable, toEqual: true, timeout: 5))
        let expected: [String] = ["welcome", "source", "permission", "permission-denied", "provider-picker", "auth", "calendar-pick", "ready", "today", "month", "tomorrow", "event", "read-only", "no-link", "search", "search-empty", "empty", "offline", "instant", "generating", "created", "creation-error", "opening", "rooms", "room-editor", "schedule", "conflict", "timezones", "recurrence", "review", "saved", "editing", "series", "delete", "partial", "reminder", "full-alert", "active", "notification-blocked", "auto-open", "accounts", "reconnect", "disconnect", "calendar-settings", "routing", "link-rules", "shortcuts", "shortcut-conflict", "notifications", "appearance", "general", "privacy", "diagnostics", "update", "reminders", "new-reminder", "quick-add", "link-choices", "hidden-events", "saved-details", "write-error", "reminder-permission", "all-day", "private-alert", "purchase", "checkout-pending", "checkout-canceled", "checkout-failed", "license-entry", "license-activating", "license-invalid", "license-active", "restore-license", "device-limit", "license-deactivate", "offline-license", "license-recheck-required", "license-revoked", "license-settings"]
        for (index, id) in expected.enumerated() {
            XCTAssertEqual(label.value as? String, id)
            XCTAssertTrue(app.staticTexts["development.fixture-label"].exists)
            if ["today", "month", "rooms", "schedule", "license-entry"].contains(id) {
                let image = XCTAttachment(screenshot: app.windows.firstMatch.screenshot())
                image.name = "native-light-" + id
                image.lifetime = .keepAlways
                add(image)
            }
            if index < expected.count - 1 { next.click() }
        }
        XCTAssertFalse(next.isEnabled)
        app.terminate()
    }
}
