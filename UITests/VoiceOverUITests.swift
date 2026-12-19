import XCTest

@MainActor
final class VoiceOverUITests: MorrowUITestCase {
    @available(macOS 27.0, *)
    func testVoiceOverReadsPrimaryActions() async throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--fixtures", "--ui-testing", "--appearance", "Light"]
        app.launch()
        defer { app.terminate() }
        app.openMorrowPopover()
        let service = XCUIDevice.shared.voiceOverService
        let wasEnabled = service.isEnabled
        defer {
            if !wasEnabled && service.isEnabled { XCTAssertNoThrow(try service.disable()) }
        }
        if !wasEnabled {
            try service.enable()
            let deadline = ContinuousClock.now.advanced(by: .seconds(10))
            while !service.isEnabled && ContinuousClock.now < deadline {
                try await Task.sleep(for: .milliseconds(100))
            }
        }
        XCTAssertTrue(service.isEnabled, "The macOS VoiceOver service did not become available.")
        app.activate()
        app.openMorrowPopover()
        XCTAssertTrue(app.buttons["shell.pin"].waitForExistence(timeout: 5))
        var speech = [try service.currentSpeech().utterance]
        for _ in 0..<24 {
            speech.append(try service.moveForward().utterance)
            if speech.contains(where: { $0.contains("Join meeting") }) { break }
        }
        let attachment = XCTAttachment(string: speech.joined(separator: "\n"))
        attachment.name = "VoiceOver primary action speech"
        attachment.lifetime = .keepAlways
        add(attachment)
        XCTAssertTrue(speech.contains(where: { $0.contains("Pin") }))
        XCTAssertTrue(speech.contains(where: { $0.contains("Join meeting") }))
    }
}
