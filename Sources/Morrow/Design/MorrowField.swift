import SwiftUI

private struct MorrowField: ViewModifier {
    @Environment(\.colorScheme) private var scheme
    @Environment(\.isEnabled) private var enabled
    @Environment(\.isFocused) private var focused
    @Environment(\.colorSchemeContrast) private var contrast
    @State private var hovered = false

    func body(content: Content) -> some View {
        let palette = Palette(scheme)
        let border = focused ? palette.accent : hovered || contrast == .increased ? palette.muted : palette.fieldLine
        content
            .textFieldStyle(.plain)
            .morrowFont(13)
            .padding(.horizontal, 10).padding(.vertical, 5)
            .frame(maxWidth: .infinity, minHeight: 34, alignment: .leading)
            .background(palette.field, in: .rect(cornerRadius: 9))
            .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(border, lineWidth: focused ? 1.5 : 1))
            .contentShape(.rect(cornerRadius: 9))
            .opacity(enabled ? 1 : 0.6)
            .onHover { hovered = $0 }
    }
}

extension View {
    func morrowField() -> some View { modifier(MorrowField()) }
}
