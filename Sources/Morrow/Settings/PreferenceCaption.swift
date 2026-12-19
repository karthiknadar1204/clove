import SwiftUI

struct PreferenceCaption: View {
    let text: String
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Text(text)
            .morrowFont(11.5)
            .foregroundStyle(Palette(scheme).muted)
            .lineSpacing(1.5)
            .fixedSize(horizontal: false, vertical: true)
    }
}
