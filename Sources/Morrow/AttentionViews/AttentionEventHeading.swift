import SwiftUI
import MorrowCore

struct AttentionEventHeading: View {
    let event: AttentionEvent
    let privateTitles: Bool

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(AttentionText.title(event, privateTitles: privateTitles))
                .morrowFont(18, weight: .semibold).fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader).accessibilityIdentifier("attention.event-title")
            Text(AttentionText.interval(event)).morrowFont(12).foregroundStyle(Palette(scheme).muted)
                .accessibilityIdentifier("attention.event-time")
            Label(privateTitles ? "Calendar event" : event.calendarLabel, systemImage: "calendar").morrowFont(11).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if !event.isAllDay, event.meetURL != nil { Label("Google Meet", systemImage: "video.fill").morrowFont(11, weight: .medium).foregroundStyle(Palette(scheme).accent) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(13)
        .background(Palette(scheme).tint, in: .rect(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Palette(scheme).tintLine))
    }
}
