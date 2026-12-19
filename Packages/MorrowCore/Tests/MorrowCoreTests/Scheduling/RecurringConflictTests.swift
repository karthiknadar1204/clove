import Foundation
import Testing
@testable import MorrowCore

struct RecurringConflictTests {
    private let now = Date(timeIntervalSince1970: 1_760_000_000)

    private func date(_ value: String) throws -> Date {
        try #require(ISO8601DateFormatter().date(from: value))
    }

    private func busy(_ id: String, at start: Date, seconds: TimeInterval) -> CalendarOccurrence {
        let identity = OccurrenceIdentity(sourceID: "source", accountID: "owner", calendarID: "calendar", providerEventID: id, originalStart: start)
        return CalendarOccurrence(identity: identity, title: id, span: .timed(start: start, end: start.addingTimeInterval(seconds), timeZoneID: "UTC"))
    }

    private func coverage(_ request: ConflictRequest, events: [CalendarOccurrence]) -> [ConflictCalendarCoverage] {
        request.windows.map { window in
            let inside = events.filter { event in
                guard let start = event.span.start, let end = event.span.end else { return false }
                return start < window.end && end > window.start
            }
            return ConflictCalendarCoverage(sourceID: "source", calendarID: "calendar", window: window, events: inside, checkedAt: now)
        }
    }

    private func report(_ request: ConflictRequest, events: [CalendarOccurrence]) -> ConflictReport {
        ConflictChecker.check(request: request, expected: ["source:calendar"], coverage: coverage(request, events: events),
                              now: now, excluding: nil, scope: .occurrence)
    }

    @Test(arguments: [
        (RecurrenceRule.Frequency.daily, "2026-03-08T13:00:00Z"),
        (.weekly, "2026-03-14T13:00:00Z"),
        (.monthly, "2026-04-07T13:00:00Z"),
        (.yearly, "2027-03-07T14:00:00Z")
    ])
    func laterConflictsFollowTheLocalClock(frequency: RecurrenceRule.Frequency, later: String) throws {
        let start = try date("2026-03-07T14:00:00Z")
        let next = try date(later)
        let span = EventSpan.timed(start: start, end: start.addingTimeInterval(1800), timeZoneID: "America/New_York")
        let request = try ConflictRequest(span: span, recurrence: RecurrenceRule(frequency: frequency, end: .count(2)))
        let events = [busy("later", at: next, seconds: 2700), busy("adjacent", at: next.addingTimeInterval(-1800), seconds: 1800)]
        let check = report(request, events: events)
        #expect(check.isComplete)
        #expect(check.overlaps.map(\.title) == ["later"])
        #expect(check.alternatives.first == start.addingTimeInterval(2700))
    }

    @Test func allDayPreservesCalendarDaysAndExclusiveEndsAcrossDST() throws {
        let span = EventSpan.allDay(start: try LocalDay(year: 2026, month: 3, day: 7),
                                    exclusiveEnd: try LocalDay(year: 2026, month: 3, day: 9), timeZoneID: "America/New_York")
        let rule = RecurrenceRule(frequency: .weekly, end: .until(try LocalDay(year: 2026, month: 3, day: 14)))
        let request = try ConflictRequest(span: span, recurrence: rule)
        let events = [
            busy("last minute", at: try date("2026-03-16T03:59:00Z"), seconds: 60),
            busy("after", at: try date("2026-03-16T04:00:00Z"), seconds: 900),
            busy("past end", at: try date("2026-03-21T12:00:00Z"), seconds: 900)
        ]
        let check = report(request, events: events)
        #expect(check.isComplete)
        #expect(check.overlaps.map(\.title) == ["last minute"])
        #expect(check.alternatives.isEmpty)
    }

    @Test func missingOrStaleLaterWindowNeverReportsFree() throws {
        let start = try date("2026-02-01T10:00:00Z")
        let span = EventSpan.timed(start: start, end: start.addingTimeInterval(1800), timeZoneID: "UTC")
        let request = try ConflictRequest(span: span, recurrence: RecurrenceRule(frequency: .yearly, end: .count(2)))
        let loaded = coverage(request, events: [busy("first", at: start, seconds: 1800)])
        let first = try #require(loaded.first)
        let last = try #require(loaded.last)
        let stale = ConflictCalendarCoverage(sourceID: last.sourceID, calendarID: last.calendarID, window: last.window,
                                             events: [], checkedAt: now.addingTimeInterval(-301))
        for reads in [[first], [first, stale]] {
            let check = ConflictChecker.check(request: request, expected: [first.key], coverage: reads, now: now, excluding: nil, scope: .occurrence)
            #expect(check.isComplete == false)
            #expect(check.missing == [first.key])
            #expect(check.alternatives.isEmpty)
            #expect(check.overlaps.map(\.title) == ["first"])
        }
    }

    @Test func denseSeriesCrossesWindowLimitAndReportsASpanningConflictOnlyOnce() throws {
        let start = try date("2026-03-07T23:45:00Z")
        let span = EventSpan.timed(start: start, end: start.addingTimeInterval(1800), timeZoneID: "UTC")
        let request = try ConflictRequest(span: span, recurrence: RecurrenceRule(frequency: .daily, end: .count(100)))
        #expect(request.windows.count == 2)
        let events = [
            busy("spanning", at: start.addingTimeInterval(89 * 86400), seconds: 3 * 86400),
            busy("last", at: start.addingTimeInterval(99 * 86400 + 900), seconds: 900),
            busy("after", at: start.addingTimeInterval(100 * 86400), seconds: 900)
        ]
        let check = report(request, events: events)
        #expect(check.isComplete)
        #expect(check.overlaps.map(\.title) == ["spanning", "last"])
    }

    @Test func selectedWeekdaysSkipOffWeeksAndHonorInclusiveUntil() throws {
        let start = try date("2026-03-02T14:00:00Z")
        let span = EventSpan.timed(start: start, end: start.addingTimeInterval(1800), timeZoneID: "America/New_York")
        let rule = RecurrenceRule(frequency: .weekly, interval: 2, weekdays: [2, 4],
                                  end: .until(try LocalDay(year: 2026, month: 3, day: 18)))
        let request = try ConflictRequest(span: span, recurrence: rule)
        let events = [
            busy("Wednesday", at: try date("2026-03-04T14:00:00Z"), seconds: 600),
            busy("skipped", at: try date("2026-03-09T13:00:00Z"), seconds: 600),
            busy("last", at: try date("2026-03-18T13:00:00Z"), seconds: 600)
        ]
        let check = report(request, events: events)
        #expect(check.isComplete)
        #expect(check.overlaps.map(\.title) == ["Wednesday", "last"])
    }

    @Test func occurrenceLimitDistinguishesExactlyFullFromTruncatedRepeatUntil() throws {
        let start = try date("2026-01-01T09:00:00Z")
        let day = LocalDay(containing: start, in: .gmt)
        let span = EventSpan.timed(start: start, end: start.addingTimeInterval(1800), timeZoneID: "UTC")
        let exact = RecurrenceRule(frequency: .daily, end: .until(try #require(day.adding(days: 254))))
        let longer = RecurrenceRule(frequency: .daily, end: .until(try #require(day.adding(days: 255))))
        let complete = try ConflictRequest(span: span, recurrence: exact)
        let partial = try ConflictRequest(span: span, recurrence: longer)
        #expect(report(complete, events: []).isComplete)
        #expect(report(partial, events: []).truncatedAfter == 255)
    }

    @Test(arguments: [RecurrenceRule.Frequency.daily, .yearly])
    func longSeriesExplicitlyReportsPartialCoverage(_ frequency: RecurrenceRule.Frequency) throws {
        let start = try date("2026-03-07T14:00:00Z")
        let span = EventSpan.timed(start: start, end: start.addingTimeInterval(1800), timeZoneID: "UTC")
        let request = try ConflictRequest(span: span, recurrence: RecurrenceRule(frequency: frequency, end: .count(1000)))
        #expect(request.windows.count <= 8)
        #expect(request.windows.allSatisfy { $0.end.timeIntervalSince($0.start) <= 93 * 86400 })
        let check = report(request, events: [busy("first", at: start, seconds: 900)])
        let checked = try #require(check.truncatedAfter)
        #expect((2..<1000).contains(checked))
        #expect(check.isComplete == false)
        #expect(check.missing.isEmpty)
        #expect(check.alternatives.isEmpty)
        #expect(check.overlaps.map(\.title) == ["first"])
    }

    @Test func seriesEditingExcludesOnlyTheSameCalendarAndSeries() throws {
        let start = try date("2026-03-07T14:00:00Z")
        let next = start.addingTimeInterval(86400)
        let span = EventSpan.timed(start: start, end: start.addingTimeInterval(1800), timeZoneID: "UTC")
        let request = try ConflictRequest(span: span, recurrence: RecurrenceRule(frequency: .daily, end: .count(2)))
        let target = busy("series", at: start, seconds: 1800)
        var child = busy("child", at: next, seconds: 1800)
        child.seriesID = "series"
        let otherID = OccurrenceIdentity(sourceID: "second", accountID: "owner", calendarID: "calendar",
                                         providerEventID: "different", originalStart: next)
        var other = CalendarOccurrence(identity: otherID, title: "other", span: child.span)
        other.seriesID = "series"
        let window = try #require(request.windows.first)
        let reads = coverage(request, events: [target, child]) + [
            ConflictCalendarCoverage(sourceID: "second", calendarID: "calendar", window: window, events: [other], checkedAt: now)
        ]
        let check = ConflictChecker.check(request: request, expected: reads.map(\.key), coverage: reads, now: now,
                                          excluding: target.identity, scope: .series)
        #expect(check.overlaps.map(\.title) == ["other"])
    }
}
