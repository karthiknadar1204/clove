import SwiftUI

struct ThemeOption: View {
    let option: AppAppearance
    @Binding var selection: AppAppearance
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let palette = Palette(scheme)
        let active = option == selection
        Button { selection = option } label: {
            VStack(spacing: 7) {
                preview(Palette(option.colorScheme ?? .light))
                    .overlay {
                        if option == .system {
                            preview(Palette(.dark))
                                .mask { HStack(spacing: 0) { Color.clear; Color.white } }
                        }
                    }
                    .clipShape(.rect(cornerRadius: 8))
                    .overlay {
                        RoundedRectangle(cornerRadius: 8)
                            .strokeBorder(active ? palette.accent : palette.line, lineWidth: active ? 2 : 1)
                    }
                    .accessibilityHidden(true)
                HStack(spacing: 4) {
                    if active { Image(systemName: "checkmark.circle.fill").accessibilityHidden(true) }
                    Text(option == .system ? "System" : option.rawValue)
                }
                .morrowFont(12, weight: active ? .semibold : .medium)
                .foregroundStyle(active ? palette.accent : palette.muted)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(option.rawValue)
        .accessibilityAddTraits(active ? [.isSelected] : [])
        .help(option.rawValue)
    }

    private func preview(_ palette: Palette) -> some View {
        HStack(spacing: 0) {
            Rectangle().fill(palette.soft).frame(width: 25)
                .overlay { Capsule().fill(palette.accent).frame(width: 16, height: 5).offset(y: -10) }
            VStack(alignment: .leading, spacing: 5) {
                Capsule().fill(palette.ink).frame(width: 32, height: 4)
                Capsule().fill(palette.line).frame(height: 4)
                Capsule().fill(palette.line).frame(height: 4)
            }
            .padding(9)
        }
        .frame(height: 51)
        .background(palette.paper)
    }
}
