import SwiftUI

struct EventRow: View {
    let event: AgendaItem
    let session: ShellSession
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Text(event.time).morrowFont(11).monospacedDigit()
                .foregroundStyle(Palette(scheme).muted).frame(width: 44, alignment: .leading).padding(.top, 3)
            Rectangle().fill(Palette(scheme).provider(event.provider)).frame(width: 2)
            VStack(alignment: .leading, spacing: 3) {
                Button(event.title) { session.request(event.provider == nil ? .noLink : .event) }
                    .buttonStyle(.plain).morrowFont(12, weight: .medium)
                    .fixedSize(horizontal: false, vertical: true)
                Text(event.detail).morrowFont(10.5).foregroundStyle(Palette(scheme).muted)
            }.frame(maxWidth: .infinity, alignment: .leading)
            Button(event.provider == nil ? "Open" : "Join", systemImage: "arrow.up.right") {
                session.unavailable(event.provider == nil ? "Opening a calendar event" : "Joining a meeting", phase: 4)
            }.buttonStyle(MorrowButtonStyle(quiet: true))
        }.padding(.vertical, 11).fixedSize(horizontal: false, vertical: true)
    }
}
