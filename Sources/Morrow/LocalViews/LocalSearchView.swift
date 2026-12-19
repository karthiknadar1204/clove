import SwiftUI
import MorrowCore

struct LocalSearchView: View {
    @Bindable var session: ShellSession
    let workspace: LocalWorkspace
    @Environment(\.colorScheme) private var scheme
    @Environment(\.morrowTextScale) private var textScale

    private var palette: Palette { Palette(scheme) }

    var body: some View {
        let projection = workspace.projection
        let events = projection.search(session.search)
        let rooms = matchingRooms
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                IconButton(title: "Back to meetings", symbol: "chevron.left", identifier: "search.back") {
                    session.request(.today)
                }
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass").foregroundStyle(palette.muted).accessibilityHidden(true)
                    PopoverSearchField(text: $session.search)
                        .frame(maxWidth: .infinity, minHeight: 19 * textScale)
                    if !session.search.isEmpty {
                        Button("Clear search", systemImage: "xmark.circle.fill") { session.search = "" }
                            .labelStyle(.iconOnly).buttonStyle(.plain).foregroundStyle(palette.muted)
                            .accessibilityIdentifier("search.clear")
                    }
                }
                .morrowField()
            }
            Text(loadedRange(projection.state.snapshots.flatMap(\.windows)))
                .morrowFont(11).foregroundStyle(palette.muted)
                .fixedSize(horizontal: false, vertical: true)
            CalendarSyncNotice(workspace: workspace, session: session)
            if let error = workspace.actionError { NoteView(text: error, warning: true) }
            if events.isEmpty && rooms.isEmpty {
                emptyState
            }
            if !rooms.isEmpty {
                Text("Saved links").morrowFont(13, weight: .semibold).accessibilityAddTraits(.isHeader)
                ForEach(rooms) { room in LocalRoomCard(room: room, workspace: workspace, session: session) }
            }
            if !events.isEmpty { eventResults(events, projection: projection) }
        }
        .onDisappear { workspace.roomToDelete = nil }
    }

    private func eventResults(_ events: [CanonicalOccurrence], projection: AgendaProjection) -> some View {
        let groups = Dictionary(grouping: events) { event in
            switch event.primary.span {
            case .allDay(let day, _, _): day
            case .timed(let start, _, _): LocalDay(containing: start, in: .current)
            }
        }
        return LazyVStack(alignment: .leading, spacing: 12) {
            ForEach(groups.keys.sorted(), id: \.self) { day in
                VStack(alignment: .leading, spacing: 0) {
                    if let date = day.date(in: .current) {
                        Text(date, format: .dateTime.weekday(.abbreviated).month(.abbreviated).day().year())
                            .morrowFont(12, weight: .semibold).accessibilityAddTraits(.isHeader)
                    }
                    ForEach(groups[day] ?? []) { event in
                        LocalEventRow(event: event, origin: .search, session: session, projection: projection)
                        Divider().overlay(palette.line)
                    }
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .morrowFont(21).foregroundStyle(palette.accent).accessibilityHidden(true)
            Text(session.search.isEmpty ? "Nothing to search yet" : "No matching events or links")
                .morrowFont(14, weight: .semibold).accessibilityAddTraits(.isHeader)
            Text("Try a shorter phrase or choose another calendar.")
                .morrowFont(12).foregroundStyle(palette.muted)
            Button("Choose calendars") { session.requestSettings(.calendarSettings) }
                .buttonStyle(MorrowButtonStyle())
        }
        .multilineTextAlignment(.center).padding(16)
        .frame(maxWidth: .infinity)
        .background(palette.soft, in: .rect(cornerRadius: 12))
    }

    private var matchingRooms: [SavedRoom] {
        let term = session.search.trimmingCharacters(in: .whitespacesAndNewlines)
        if term.isEmpty { return workspace.state.rooms }
        return workspace.state.rooms.filter {
            [$0.name, $0.hostLabel, $0.link.value].contains { $0.localizedStandardContains(term) }
        }
    }

    private func loadedRange(_ windows: [LoadedWindow]) -> String {
        var ranges: [LoadedWindow] = []
        for window in windows.sorted(by: { $0.start < $1.start }) {
            if let last = ranges.last, last.end >= window.start {
                ranges[ranges.count - 1] = LoadedWindow(start: last.start, end: max(last.end, window.end))
            } else {
                ranges.append(window)
            }
        }
        guard !ranges.isEmpty else { return "Saved links only. No calendar dates loaded." }
        let dates = ranges.map {
            let start = $0.start.formatted(date: .abbreviated, time: .omitted)
            let end = $0.end.addingTimeInterval(-1).formatted(date: .abbreviated, time: .omitted)
            return start + " – " + end
        }
        return "Loaded dates · " + dates.joined(separator: " and ")
    }
}
