import SwiftUI

struct PreferenceLink: View {
    let title: String
    let symbol: String
    let value: String
    let action: () -> Void
    @Environment(\.colorScheme) private var scheme
    @State private var hovered = false

    var body: some View {
        let palette = Palette(scheme)
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: symbol).frame(width: 18).foregroundStyle(palette.accent)
                Text(title).morrowFont(13, weight: .medium).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Text(value).morrowFont(12).foregroundStyle(palette.muted)
                    .multilineTextAlignment(.trailing)
                Image(systemName: "chevron.right").morrowFont(10, weight: .semibold).foregroundStyle(palette.muted)
            }
            .padding(.horizontal, 7)
            .padding(.vertical, 6)
            .background(hovered ? palette.soft : .clear, in: .rect(cornerRadius: 7))
            .padding(.horizontal, -7)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
        .accessibilityLabel(title)
        .accessibilityValue(value)
    }
}
