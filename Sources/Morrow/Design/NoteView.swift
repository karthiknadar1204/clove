import SwiftUI

struct NoteView: View {
    let text: String
    var warning = false
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Label(text, systemImage: warning ? "exclamationmark.triangle" : "info.circle")
            .morrowFont(11.5)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 10).padding(.vertical, 9)
            .foregroundStyle(warning ? Palette(scheme).warning : Palette(scheme).muted)
            .background(warning ? Palette(scheme).warningBackground : Palette(scheme).soft, in: .rect(cornerRadius: 10))
    }
}
