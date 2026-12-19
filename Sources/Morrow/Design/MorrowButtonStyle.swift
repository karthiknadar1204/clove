import SwiftUI

struct MorrowButtonStyle: ButtonStyle {
    var primary = false
    var quiet = false
    var expands = false

    func makeBody(configuration: Configuration) -> some View {
        StyledLabel(configuration: configuration, primary: primary, quiet: quiet, expands: expands)
    }

    private struct StyledLabel: View {
        let configuration: ButtonStyleConfiguration
        let primary: Bool
        let quiet: Bool
        let expands: Bool
        @Environment(\.colorScheme) private var scheme
        @Environment(\.isEnabled) private var enabled
        @State private var hovered = false

        var body: some View {
            let palette = Palette(scheme)
            let highlight = hovered && enabled
            let fill = primary ? palette.accent : quiet ? Color.clear : palette.elevated
            let border = primary || quiet ? Color.clear : highlight ? palette.tintLine : palette.fieldLine
            let normalText = quiet && !highlight ? palette.muted : palette.ink
            configuration.label
                .morrowFont(12, weight: primary ? .semibold : .medium)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, quiet ? 7 : 11).padding(.vertical, quiet ? 4 : 7)
                .frame(minHeight: quiet ? 28 : 34)
                .frame(maxWidth: primary || expands ? .infinity : nil)
                .foregroundStyle(primary ? palette.onAccent : configuration.role == .destructive ? Color.red : normalText)
                .background(fill, in: .rect(cornerRadius: 9))
                .background(highlight ? palette.soft : Color.clear, in: .rect(cornerRadius: 9))
                .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(border))
                .opacity(enabled ? (configuration.isPressed ? 0.7 : 1) : 0.5)
                .contentShape(.rect(cornerRadius: 9))
                .onHover { hovered = $0 }
        }
    }
}
