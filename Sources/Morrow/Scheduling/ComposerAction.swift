import SwiftUI

struct ComposerAction: View {
    let title: String
    let symbol: String
    let accessory: String
    let action: () -> Void
    @Environment(\.colorScheme) private var scheme
    @Environment(\.isEnabled) private var enabled
    @State private var hovered = false

    var body: some View {
        let palette = Palette(scheme)
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: symbol).frame(width: 18).foregroundStyle(palette.accent)
                Text(title).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Image(systemName: accessory).morrowFont(10, weight: .semibold).foregroundStyle(palette.muted)
            }
            .morrowFont(12, weight: .medium)
            .foregroundStyle(hovered && enabled ? palette.accent : palette.ink)
            .padding(.vertical, 7)
            .frame(minHeight: 32)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .opacity(enabled ? 1 : 0.5)
        .accessibilityLabel(title)
        .onHover { hovered = $0 }
    }
}
