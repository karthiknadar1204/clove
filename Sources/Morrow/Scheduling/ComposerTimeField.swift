import AppKit
import SwiftUI
import MorrowCore

struct ComposerTimeField: View {
    let title: String
    @Binding var text: String
    let identifier: String
    var showsTitle = true
    @State private var focused = false
    @State private var rejected = false
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let palette = Palette(scheme)
        let warning = rejected || (!focused && ClockTime(text) == nil)
        VStack(alignment: .leading, spacing: 4) {
            if showsTitle {
                Text(title).morrowFont(11, weight: .medium).foregroundStyle(palette.muted)
                    .accessibilityHidden(true)
            }
            ClockEditor(title: title, identifier: identifier, text: $text, focused: $focused, rejected: $rejected)
                .morrowField()
                .overlay {
                    if warning || focused {
                        RoundedRectangle(cornerRadius: 9)
                            .strokeBorder(warning ? palette.warning : palette.accent, lineWidth: 1.5)
                            .allowsHitTesting(false)
                    }
                }
            if warning {
                Text(showsTitle ? "Use 00:00 to 23:59." : "00:00–23:59")
                    .morrowFont(11).foregroundStyle(palette.warning)
                    .accessibilityIdentifier(identifier + ".warning")
            }
        }
    }
}

private struct ClockEditor: NSViewRepresentable {
    let title: String
    let identifier: String
    @Binding var text: String
    @Binding var focused: Bool
    @Binding var rejected: Bool
    @Environment(\.morrowTextScale) private var scale
    @Environment(\.isEnabled) private var enabled

    func makeNSView(context: Context) -> NSTextField {
        let field = NSTextField(string: text)
        field.delegate = context.coordinator
        field.isBordered = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.usesSingleLineMode = true
        field.placeholderString = "HH:mm"
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        field.setAccessibilityIdentifier(identifier)
        field.setAccessibilityHelp("Enter four digits in 24-hour time, such as 0930 or 09:30.")
        return field
    }

    func updateNSView(_ field: NSTextField, context: Context) {
        context.coordinator.control = self
        field.setAccessibilityLabel(title)
        field.isEnabled = enabled
        field.font = .monospacedDigitSystemFont(ofSize: 13 * scale, weight: .regular)
        if field.stringValue != text { field.stringValue = text }
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: NSTextField, context: Context) -> CGSize? {
        guard let width = proposal.width, width.isFinite else { return nil }
        return CGSize(width: width, height: nsView.intrinsicContentSize.height)
    }

    func makeCoordinator() -> Coordinator { Coordinator(control: self) }

    @MainActor
    final class Coordinator: NSObject, NSTextFieldDelegate {
        var control: ClockEditor

        init(control: ClockEditor) { self.control = control }

        func controlTextDidBeginEditing(_ notification: Notification) {
            control.focused = true
        }

        func controlTextDidChange(_ notification: Notification) {
            guard let field = notification.object as? NSTextField, let editor = field.currentEditor() else { return }
            let input = editor.string
            let edit = ClockTime.editingText(input)
            let accepted = edit ?? control.text
            if input != accepted {
                let position = editor.selectedRange.location + accepted.utf16.count - input.utf16.count
                editor.string = accepted
                editor.selectedRange = NSRange(location: min(accepted.utf16.count, max(0, position)), length: 0)
            }
            control.rejected = edit == nil
            if accepted != control.text { control.text = accepted }
        }

        func controlTextDidEndEditing(_ notification: Notification) {
            control.focused = false
            control.rejected = false
        }
    }
}
