import SwiftUI
import MorrowCore

struct LocalNextCard: View {
    let event: CanonicalOccurrence
    let session: ShellSession
    @Environment(\.colorScheme) private var scheme
    @Environment(\.morrowTextScale) private var scale

    var body: some View {
        let palette = Palette(scheme)
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Label(isOngoing ? "In progress" : "Up next", systemImage: "video.fill")
                    .morrowFont(11.5, weight: .semibold)
                Spacer()
                if let start = event.primary.span.start, !isOngoing {
                    Text(start, style: .relative).morrowFont(11.5, weight: .medium)
                }
            }.foregroundStyle(palette.accent)
            VStack(alignment: .leading, spacing: 3) {
                Text(session.privateTitles ? "Your next meeting" : event.primary.title)
                    .morrowFont(17, weight: .semibold).fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("agenda.next-title")
                Text(LocalEventText.span(event.primary)).morrowFont(11.5).foregroundStyle(palette.muted)
            }
            let layout = scale > 1.3 ? AnyLayout(VStackLayout(spacing: 6)) : AnyLayout(HStackLayout(spacing: 8))
            layout {
                Button("Join Google Meet", systemImage: "arrow.up.right") { session.openMeeting(event, meetOnly: true) }
                    .buttonStyle(MorrowButtonStyle(primary: true)).accessibilityIdentifier("meeting.join")
                HStack(spacing: 4) {
                    Button("Details") { session.openEvent(event, from: .meetings) }.buttonStyle(MorrowButtonStyle())
                    if let attention = session.attention {
                        IconButton(title: isOngoing ? "Scheduled time left" : "Reminder details",
                                   symbol: isOngoing ? "clock" : "bell", identifier: "attention.open-current") {
                            attention.showCurrent(eventID: event.id)
                        }
                    }
                }
            }
        }.padding(12).background(palette.tint, in: .rect(cornerRadius: 13))
            .overlay(RoundedRectangle(cornerRadius: 13).strokeBorder(palette.tintLine))
    }
    private var isOngoing: Bool { (event.primary.span.start ?? .distantFuture) <= (session.attention?.now ?? .now) }
}
