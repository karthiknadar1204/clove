import SwiftUI

struct FormField: View {
    let title: String
    @Binding var text: String
    var identifier = ""
    var placeholder = ""
    @Environment(\.colorScheme) private var scheme
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).morrowFont(11, weight: .medium).foregroundStyle(Palette(scheme).muted)
                .accessibilityHidden(true)
            TextField(title, text: $text, prompt: Text(placeholder))
                .focused($focused)
                .morrowField()
                .overlay {
                    if focused { RoundedRectangle(cornerRadius: 9).strokeBorder(Palette(scheme).accent, lineWidth: 1.5).allowsHitTesting(false) }
                }
                .accessibilityLabel(title).accessibilityIdentifier(identifier)
        }
    }
}
