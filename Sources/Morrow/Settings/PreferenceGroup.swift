import SwiftUI

struct PreferenceGroup<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let palette = Palette(scheme)
        VStack(alignment: .leading, spacing: 8) {
            if !title.isEmpty {
                Text(title)
                    .morrowFont(13, weight: .semibold)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.leading, 2)
            }
            VStack(alignment: .leading, spacing: 11) { content }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 13)
                .padding(.horizontal, 15)
                .background(palette.elevated, in: .rect(cornerRadius: 13))
                .overlay { RoundedRectangle(cornerRadius: 13).strokeBorder(palette.line) }
        }
    }
}
