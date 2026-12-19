import AppKit
import SwiftUI

struct PopoverSearchField: NSViewRepresentable {
    @Binding var text: String
    @Environment(\.morrowTextScale) private var scale

    func makeNSView(context: Context) -> SearchTextField {
        let field = SearchTextField(string: text)
        field.placeholderString = "Search events and saved links"
        field.isBordered = false
        field.isBezeled = false
        field.drawsBackground = false
        field.usesSingleLineMode = true
        field.lineBreakMode = .byTruncatingTail
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        field.isEditable = true
        field.isSelectable = true
        field.delegate = context.coordinator
        field.setAccessibilityLabel("Search")
        field.setAccessibilityIdentifier("search.query")
        return field
    }
    func updateNSView(_ field: SearchTextField, context: Context) {
        context.coordinator.text = $text
        if field.stringValue != text { field.stringValue = text }
        field.font = .systemFont(ofSize: 13 * scale)
    }
    func sizeThatFits(_ proposal: ProposedViewSize, nsView: SearchTextField, context: Context) -> CGSize? {
        guard let width = proposal.width, width.isFinite else { return nil }
        return CGSize(width: width, height: nsView.intrinsicContentSize.height)
    }

    func makeCoordinator() -> Coordinator { Coordinator(text: $text) }
    static func dismantleNSView(_ field: SearchTextField, coordinator: Coordinator) { field.stopObservingWindow() }

    @MainActor
    final class Coordinator: NSObject, NSTextFieldDelegate {
        var text: Binding<String>
        init(text: Binding<String>) { self.text = text }
        func controlTextDidChange(_ notification: Notification) {
            guard let field = notification.object as? NSTextField else { return }
            text.wrappedValue = field.stringValue
        }
    }
}

@MainActor
final class SearchTextField: NSTextField {
    private var windowObserver: NSObjectProtocol?
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        stopObservingWindow()
        guard let window else { return }
        windowObserver = NotificationCenter.default.addObserver(forName: NSWindow.didBecomeKeyNotification, object: window, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.focusWhenVisible() }
        }
        DispatchQueue.main.async { [weak self] in self?.focusWhenVisible() }
    }
    func focusWhenVisible() {
        guard let window, window.isKeyWindow, window.isVisible else { return }
        window.makeFirstResponder(self)
    }
    func stopObservingWindow() {
        if let windowObserver { NotificationCenter.default.removeObserver(windowObserver) }
        windowObserver = nil
    }
}
