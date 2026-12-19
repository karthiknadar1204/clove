import AppKit
import XCTest

@MainActor
class MorrowUITestCase: XCTestCase {
    override func setUpWithError() throws {
        try super.setUpWithError()
        continueAfterFailure = false
        addUIInterruptionMonitor(withDescription: "Stop at external system dialogs") { _ in
            XCTFail("An external system dialog blocked the test. Dismiss it manually before rerunning; the test must not choose system permissions.")
            return true
        }
    }

    override func tearDown() async throws {
        await MainActor.run { XCUIApplication().terminate() }
        try await super.tearDown()
    }

    func verifyCopy(_ action: () -> Void, matches: (String) -> Bool) throws {
        let board = NSPasteboard.general
        let version = board.changeCount
        let previous = try (board.pasteboardItems ?? []).map { item in
            let duplicate = NSPasteboardItem()
            for type in item.types {
                guard let data = item.data(forType: type), duplicate.setData(data, forType: type) else {
                    throw XCTSkip("Cannot preserve every clipboard format for the Copy test.")
                }
            }
            return duplicate
        }
        guard board.changeCount == version else { throw XCTSkip("The clipboard is in use.") }
        action()
        let copiedVersion = board.changeCount
        guard copiedVersion != version, let value = board.string(forType: .string), matches(value) else {
            return XCTFail("The Copy action did not produce the expected test value.")
        }
        guard board.changeCount == copiedVersion else { return }
        board.clearContents()
        if !previous.isEmpty { XCTAssertTrue(board.writeObjects(previous)) }
    }
}
