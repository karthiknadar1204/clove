import SwiftUI
import MorrowCore

struct ComposerMeetLink: View {
    let link: MeetingURL
    let session: ShellSession
    let linkID: String
    let copyID: String
    let openID: String
    @State private var copied = false
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(link.value)
                .morrowFont(12, design: .monospaced)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background(Palette(scheme).tint, in: .rect(cornerRadius: 10))
                .accessibilityIdentifier(linkID)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { actions }
                VStack(spacing: 8) { actions }
            }
        }
    }

    @ViewBuilder private var actions: some View {
        Button(copied ? "Copied" : "Copy link", systemImage: copied ? "checkmark" : "doc.on.doc") {
            session.local?.copy(link)
            copied = true
        }
        .buttonStyle(MorrowButtonStyle(primary: true))
        .accessibilityIdentifier(copyID)
        Button(link.isGoogleMeet ? "Open Meet" : "Open link", systemImage: "arrow.up.right") {
            session.meetings?.prepare([link], preferred: link)
        }
        .buttonStyle(MorrowButtonStyle(expands: true))
        .accessibilityIdentifier(openID)
    }
}
