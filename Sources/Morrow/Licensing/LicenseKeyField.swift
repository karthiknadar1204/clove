import AppKit
import SwiftUI

/// Native secure editing follows the popover's key-window lifecycle.
struct LicenseKeyField: NSViewRepresentable {
    @Binding var text: String
    var submit: () -> Void
    @Environment(\.morrowTextScale) private var scale
    func makeNSView(context: Context) -> LicenseSecureTextField {
        let field = LicenseSecureTextField(string: "")
        field.placeholderString = "License key"
        field.bezelStyle = .roundedBezel; field.isBezeled = true
        field.isEditable = true; field.isSelectable = true
        field.delegate = context.coordinator
        field.setAccessibilityLabel("License key")
        field.setAccessibilityIdentifier("license.key-input")
        return field
    }
    func updateNSView(_ field: LicenseSecureTextField, context: Context) {
        context.coordinator.text = $text; context.coordinator.submit = submit
        if field.stringValue != text { field.stringValue = text }
        field.font = .systemFont(ofSize: 13 * scale)
    }
    func makeCoordinator() -> Coordinator { Coordinator(text: $text, submit: submit) }
    static func dismantleNSView(_ field: LicenseSecureTextField, coordinator: Coordinator) {
        field.stopObservingWindow()
        if field.currentEditor() != nil { field.window?.makeFirstResponder(nil) }
        field.delegate = nil; field.stringValue = ""
    }
    @MainActor
    final class Coordinator: NSObject, NSTextFieldDelegate {
        var text: Binding<String>
        var submit: () -> Void
        init(text: Binding<String>, submit: @escaping () -> Void) { self.text = text; self.submit = submit }
        func controlTextDidChange(_ notification: Notification) {
            guard let field = notification.object as? NSTextField else { return }
            text.wrappedValue = field.stringValue
        }
        func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
            guard selector == #selector(NSResponder.insertNewline(_:)), !text.wrappedValue.isEmpty else { return false }
            submit(); return true
        }
    }
}
