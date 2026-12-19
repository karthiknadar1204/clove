import SwiftUI

struct ComposerHeading: View {
    let title: String
    let backLabel: String
    let back: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            IconButton(title: backLabel, symbol: "chevron.left", action: back)
                .accessibilityLabel(backLabel)
            HeadingView(title: title)
        }
    }
}
