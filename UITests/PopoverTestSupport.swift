import XCTest

@MainActor
extension XCUIApplication {
    func openMorrowSettings(_ section: String, file: StaticString = #filePath, line: UInt = #line) {
        activate()
        typeKey(",", modifierFlags: .command)
        let window = windows["window.settings"]
        XCTAssertTrue(window.waitForExistence(timeout: 5), file: file, line: line)
        let button = window.buttons["settings.nav." + section]
        XCTAssertTrue(button.waitForExistence(timeout: 5), file: file, line: line)
        activate()
        button.click()
    }

    func launchAnchoredPopover(pinned: Bool, file: StaticString = #filePath, line: UInt = #line) {
        launchArguments += ["--show-popover", "--fixed-test-anchor", "-keepAgendaPinned", pinned ? "YES" : "NO"]
        launch()
        activate()
        let popover = descendants(matching: .popover).firstMatch
        XCTAssertTrue(popover.waitForExistence(timeout: 8), file: file, line: line)
    }

    func openMorrowPopover(file: StaticString = #filePath, line: UInt = #line) {
        let pin = buttons["shell.pin"]
        if pin.exists {
            if !pin.isHittable { activate() }
            return
        }
        if state != .runningForeground { activate() }
        let status = descendants(matching: .any)["morrow.status"]
        if !status.exists {
            menuBars.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.75, dy: 0)).hover()
        }
        XCTAssertTrue(status.waitForExistence(timeout: 5), file: file, line: line)
        status.hover()
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", "Unpinned"), object: status)
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 5), .completed, file: file, line: line)
        if !pin.exists { status.click() }
        XCTAssertTrue(pin.waitForExistence(timeout: 5), file: file, line: line)
        if !pin.isHittable { activate() }
    }
}
