import SwiftUI

struct IconButton: View {
    let title: String
    let symbol: String
    var selected = false
    var identifier = ""
    let action: () -> Void
    @Environment(\.colorScheme) private var scheme
    @State private var hovered = false

    var body: some View {
        let palette = Palette(scheme)
        Button(action: action) {
            Label(title, systemImage: symbol)
                .labelStyle(.iconOnly)
                .morrowFont(13, weight: .medium)
                .foregroundStyle(selected ? palette.accent : hovered ? palette.ink : palette.muted)
                .frame(width: 28, height: 28)
                .background(selected ? palette.tint : hovered ? palette.soft : .clear, in: .rect(cornerRadius: 7))
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
        .accessibilityIdentifier(identifier)
        .help(title)
    }
}
