import SwiftUI
import MorrowCore

struct ShellHeader: View {
    let session: ShellSession
    var companion = false
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: "circle.hexagongrid")
                .morrowFont(18).foregroundStyle(Palette(scheme).accent)
                .frame(width: 27, height: 27)
                .background(Palette(scheme).tint, in: .rect(cornerRadius: 9))
                .accessibilityHidden(true)
            Text("morrow").morrowFont(16, weight: .semibold).tracking(-0.5).padding(.leading, 3)
            Spacer()
            if session.updates.pendingVersion != nil {
                IconButton(title: "Review available update", symbol: "arrow.down.circle.fill", selected: true, identifier: "shell.update") {
                    session.requestSettings(.update)
                }
            }
            if !companion {
                IconButton(title: session.model.popoverPolicy.isPinned ? "Unpin popover" : "Pin popover",
                           symbol: session.model.popoverPolicy.isPinned ? "pin.fill" : "pin",
                           selected: session.model.popoverPolicy.isPinned, identifier: "shell.pin", action: session.togglePin)
                    .accessibilityValue(session.model.popoverPolicy.isPinned ? "Pinned" : "Unpinned")
            }
            IconButton(title: "Settings", symbol: "slider.horizontal.3", identifier: "shell.settings") { session.request(.general) }
            if !companion {
                IconButton(title: "Close popover", symbol: "xmark", identifier: "shell.close", action: session.close)
            }
        }
        .padding(.horizontal, 16).frame(minHeight: 50)
    }
}
