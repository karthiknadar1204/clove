import SwiftUI

struct DetailPair: View {
    let label: String
    let value: String
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Text(label).foregroundStyle(Palette(scheme).muted).frame(width: 78, alignment: .leading)
            Text(value).frame(maxWidth: .infinity, alignment: .leading).textSelection(.enabled)
        }.morrowFont(12).padding(.vertical, 7).accessibilityElement(children: .combine)
            .accessibilityLabel(label + ", " + value)
    }
}
