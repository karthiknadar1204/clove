import SwiftUI

struct MorrowPicker<Value: Hashable>: View {
    enum Style { case field, row }

    let title: String
    @Binding var selection: Value
    let options: [MorrowOption<Value>]
    let systemImage: String
    let style: Style
    @Environment(\.colorScheme) private var scheme
    @Environment(\.isEnabled) private var enabled
    @Environment(PickerPresentation.self) private var presentation
    @State private var id = UUID()
    @State private var hovered = false
    @FocusState private var focused: Bool
    private var expanded: Bool { presentation.active == id }

    init(_ title: String, selection: Binding<Value>, options: [MorrowOption<Value>], systemImage: String, style: Style = .field) {
        self.title = title
        _selection = selection
        self.options = options
        self.systemImage = systemImage
        self.style = style
    }

    var body: some View {
        let palette = Palette(scheme)
        let name = options.first { $0.id == selection }?.name ?? (options.isEmpty ? "None available" : "Choose…")
        VStack(alignment: .leading, spacing: 4) {
            if style == .field {
                Text(title).morrowFont(11, weight: .medium).foregroundStyle(palette.muted)
                    .accessibilityHidden(true)
            }
            Button { presentation.active = id } label: {
                switch style {
                case .field:
                    label(name)
                        .morrowField()
                        .overlay {
                            if expanded { RoundedRectangle(cornerRadius: 9).strokeBorder(palette.accent, lineWidth: 1.5) }
                        }
                case .row:
                    label(name)
                        .morrowFont(12, weight: .medium)
                        .foregroundStyle((hovered || expanded) && enabled ? palette.accent : palette.ink)
                        .padding(.vertical, 7)
                        .frame(minHeight: 32)
                        .opacity(enabled ? 1 : 0.5)
                        .contentShape(.rect)
                        .onHover { hovered = $0 }
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel(title).accessibilityValue(name)
            .accessibilityHint("Show choices")
            .disabled(options.isEmpty)
            .focused($focused)
            .anchorPreference(key: PickerAnchor.self, value: .bounds) { bounds in
                guard expanded else { return nil }
                return PickerAnchor(bounds: bounds, title: title, options: options.map(\.name),
                                    selected: options.firstIndex { $0.id == selection }) { index in
                    presentation.dismiss()
                    selection = options[index].id
                }
            }
            .onChange(of: expanded) { if !expanded { focused = true } }
            .onDisappear { if expanded { presentation.dismiss() } }
        }
    }

    private func label(_ name: String) -> some View {
        let palette = Palette(scheme)
        return HStack(spacing: style == .row ? 8 : 9) {
            Image(systemName: systemImage).frame(width: style == .row ? 18 : nil)
                .foregroundStyle(palette.accent).accessibilityHidden(true)
            Text(name).lineLimit(2).truncationMode(.middle).multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: expanded ? "chevron.up" : "chevron.down")
                .morrowFont(style == .row ? 10 : 11, weight: .semibold).foregroundStyle(palette.muted)
                .accessibilityHidden(true)
        }
    }
}
