import AppKit

final class CompanionWindow: NSWindow {
    override func cancelOperation(_ sender: Any?) { performClose(sender) }
}
