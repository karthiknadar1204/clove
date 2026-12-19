import SwiftUI
import MorrowCore

struct LocalEventRow: View {
    let event: CanonicalOccurrence
    let origin: EventOrigin
    let session: ShellSession
    let projection: AgendaProjection
    @Environment(\.colorScheme) private var scheme
    @Environment(\.morrowTextScale) private var scale

    var body: some View {
        let palette = Palette(scheme)
        let link = projection.link(for: event)
        let time = LocalEventText.time(event.primary)
        let title = session.privateTitles ? "Calendar event" : event.primary.title
        let details = metadata
        let layout = scale > 1.3 ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4)) : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 9))
        HStack(spacing: 6) {
            Button { session.openEvent(event, from: origin) } label: {
                layout {
                    Text(time).morrowFont(11.5, weight: .medium)
                        .monospacedDigit().foregroundStyle(palette.muted)
                        .frame(minWidth: 60, alignment: .leading)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(title)
                            .morrowFont(13, weight: .semibold).fixedSize(horizontal: false, vertical: true)
                        if !details.isEmpty { Text(details).morrowFont(11).foregroundStyle(palette.muted) }
                    }
                    .padding(.leading, 10)
                    .overlay(alignment: .leading) {
                        Capsule().fill(link?.isGoogleMeet == true ? palette.provider(.google) : palette.accent).frame(width: 3)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .multilineTextAlignment(.leading).contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(title)
            .accessibilityValue(details.isEmpty ? time : time + ", " + details)
            .accessibilityIdentifier("event.details." + event.id)
            if let link {
                IconButton(title: link.openingLabel, symbol: link.isGoogleMeet ? "video.fill" : "arrow.up.right",
                           identifier: "event.open." + event.id) { session.openMeeting(event) }
                    .background(palette.soft, in: .rect(cornerRadius: 8))
            }
        }.padding(.vertical, session.attention?.agendaDensity == .compact ? 5 : 8)
    }

    private var metadata: String {
        let identity = event.primary.identity
        let name = session.privateTitles ? nil : projection.state.snapshots
            .first { $0.sourceID == identity.sourceID }?.calendars
            .first { $0.id == identity.calendarID }?.name
        return [name, event.writableIdentity == nil ? "Read-only" : nil, event.primary.isRecurring ? "Repeats" : nil]
            .compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
    }
}
