import SwiftUI
import MorrowCore

struct LocalCalendarView: View {
    let session: ShellSession
    let workspace: LocalWorkspace
    @Environment(\.colorScheme) private var scheme
    @Environment(\.morrowTextScale) private var scale

    private var palette: Palette { Palette(scheme) }

    var body: some View {
        let day = session.selectedDate
        let date = day.date(in: .current)
        let projection = workspace.projection
        let events = projection.on(day)
        VStack(alignment: .leading, spacing: 12) {
            VStack(spacing: 6) {
                monthHeading(date)
                LocalMonthGrid(month: session.month, selectedDay: day, today: LocalDay(containing: .now, in: .current),
                               cursor: nil, identifier: "calendar") { date in
                    projection.state.visible.contains { $0.primary.span.overlaps(day: date, in: .current) }
                } select: { session.selectedDay = $0.day }
            }
            CalendarSyncNotice(workspace: workspace, session: session)
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .firstTextBaseline) {
                    Text(date?.formatted(.dateTime.weekday(.wide).month(.wide).day()) ?? "Selected date")
                        .morrowFont(13, weight: .semibold)
                        .accessibilityAddTraits(.isHeader)
                    Spacer(minLength: 4)
                    if !events.isEmpty {
                        Text(events.count == 1 ? "1 event" : "\(events.count) events")
                            .morrowFont(11).foregroundStyle(palette.muted)
                    }
                }
                .padding(.vertical, 8)
                Divider().overlay(palette.line)
                if !workspace.canReadAgenda {
                    Button("Connect a calendar", systemImage: "calendar.badge.plus") { session.request(.source) }
                        .buttonStyle(MorrowButtonStyle(quiet: true))
                } else if events.isEmpty {
                    Text(workspace.isRefreshing || session.google?.syncing == true ? "Loading events…" : "No events to show for this date.")
                        .morrowFont(12).foregroundStyle(palette.muted).padding(.vertical, 8)
                }
                ForEach(events) { event in
                    LocalEventRow(event: event, origin: .calendar, session: session, projection: projection)
                    if event.id != events.last?.id { Divider().overlay(palette.line) }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 11).padding(.vertical, 2)
            .background(palette.elevated, in: .rect(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(palette.line))
            let layout = scale > 1.4 ? AnyLayout(VStackLayout(spacing: 6)) : AnyLayout(HStackLayout(spacing: 8))
            layout {
                Button("Schedule", systemImage: "calendar.badge.plus") { session.scheduling?.begin(on: day) }
                    .buttonStyle(MorrowButtonStyle(expands: true))
                    .accessibilityLabel("Schedule on this date")
                    .accessibilityIdentifier("schedule.selected-date")
                Button("Search", systemImage: "magnifyingglass") { session.request(.search) }
                    .buttonStyle(MorrowButtonStyle(quiet: true, expands: true))
            }
        }
    }

    private func monthHeading(_ date: Date?) -> some View {
        let layout = scale > 1.35 ? AnyLayout(VStackLayout(spacing: 4)) : AnyLayout(HStackLayout(spacing: 6))
        return layout {
            Text(date?.formatted(.dateTime.month(.wide).year()) ?? "Calendar")
                .morrowFont(17, weight: .semibold).accessibilityAddTraits(.isHeader)
                .frame(maxWidth: .infinity, alignment: scale > 1.35 ? .center : .leading)
            HStack(spacing: 4) {
                IconButton(title: "Previous month", symbol: "chevron.left", identifier: "calendar.previous") { session.moveMonth(-1) }
                Button("Today") {
                    session.browseToday()
                    session.request(.today)
                }
                .buttonStyle(MorrowButtonStyle(quiet: true))
                .background(palette.soft, in: .rect(cornerRadius: 8))
                .accessibilityIdentifier("calendar.today")
                IconButton(title: "Next month", symbol: "chevron.right", identifier: "calendar.next") { session.moveMonth(1) }
            }.fixedSize()
        }
    }
}
