import SwiftUI

struct HeadingView: View {
    let title: String
    var subtitle = ""
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title).morrowFont(19, weight: .semibold).tracking(-0.35)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if !subtitle.isEmpty {
                Text(subtitle).morrowFont(12).foregroundStyle(Palette(scheme).muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
