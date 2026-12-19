#if DEBUG
import Foundation
import MorrowCore

actor DevelopmentCalendarSource: CalendarSource {
    private var permission: CalendarPermission
    private let failing: Bool
    init(denied: Bool, undetermined: Bool = false, failing: Bool) { permission = denied ? .denied : undetermined ? .notDetermined : .fullAccess; self.failing = failing }
    func authorization() -> CalendarPermission { permission }
    func requestAccess() -> CalendarPermission { permission = .fullAccess; return .fullAccess }
    func fetch(windows: [LoadedWindow], selectedCalendars: Set<String>?, now: Date) -> [SourceFetchResult] {
        var calendar = Calendar(identifier: .gregorian); calendar.timeZone = .current
        let day = calendar.startOfDay(for: now)
        return ["a", "b"].map { source in
            let id = "controlled/" + source
            if source == "b" && failing { return .failure(sourceID: id, category: .testFailure) }
            let cal = SourceCalendar(id: "calendar-" + source, sourceID: id, accountID: source, name: source == "a" ? "TEST Work" : "TEST Read-only", sourceName: "Controlled calendar " + source, allowsModifications: source == "a", isSelected: selectedCalendars?.contains(id + ":calendar-" + source) ?? true)
            var events: [CalendarOccurrence] = []
            for index in 0..<2 {
                let date = day.addingTimeInterval(Double(10 + index) * 3600)
                let identity = OccurrenceIdentity(sourceID: id, accountID: source, calendarID: cal.id, providerEventID: "sample-\(source)-\(index)", originalStart: date)
                let link = try? MeetingURL("https://meet.google.com/test-\(source)-\(index == 0 ? "one" : "two")")
                events.append(CalendarOccurrence(identity: identity, title: "TEST Same title", span: .timed(start: date, end: date.addingTimeInterval(1800), timeZoneID: TimeZone.current.identifier), links: link.map { [$0] } ?? [], canEdit: source == "a", isRecurring: index == 0))
            }
            if source == "a", let first = try? LocalDay(year: LocalDay(containing: now, in: .current).year, month: LocalDay(containing: now, in: .current).month, day: LocalDay(containing: now, in: .current).day), let last = first.adding(days: 3) {
                events.append(CalendarOccurrence(identity: OccurrenceIdentity(sourceID: id, accountID: source, calendarID: cal.id, providerEventID: "sample-all-day", originalStart: day, originalDay: first), title: "TEST Multi-day", span: .allDay(start: first, exclusiveEnd: last, timeZoneID: TimeZone.current.identifier), canEdit: true))
            }
            if source == "a" {
                let future = day.addingTimeInterval(86400 + 12 * 3600)
                events.append(CalendarOccurrence(identity: OccurrenceIdentity(sourceID: id, accountID: source, calendarID: cal.id, providerEventID: "sample-future", originalStart: future), title: "TEST Future meeting", span: .timed(start: future, end: future.addingTimeInterval(1800), timeZoneID: TimeZone.current.identifier), links: (try? MeetingURL("https://meet.google.com/future-test-call")).map { [$0] } ?? [], canEdit: true))
            }
            if ProcessInfo.processInfo.arguments.contains("--meeting-flow-fixtures"), !events.isEmpty {
                events[0].links += (try? [MeetingURL("https://meet.google.com/alternate-test-call"), MeetingURL("https://example.com/meeting-notes")]) ?? []
            }
            return .success(SourceSnapshot(sourceID: id, sourceName: "Controlled calendar " + source, accountID: source, calendars: [cal], events: cal.isSelected ? events : [], windows: windows, lastSuccess: now))
        }
    }
}
#endif
