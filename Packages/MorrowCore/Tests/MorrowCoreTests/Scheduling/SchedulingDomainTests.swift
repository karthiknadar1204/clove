import Foundation
import Testing
@testable import MorrowCore

struct SchedulingDomainTests {
    private func day(_ year: Int, _ month: Int, _ day: Int) throws -> LocalDay {
        try LocalDay(year: year, month: month, day: day)
    }

    private func date(_ text: String) throws -> Date {
        try #require(ISO8601DateFormatter().date(from: text))
    }

    @Test func daylightSavingGapAndRepeatRequireExplicitResolution() throws {
        let gap = ZonedDateResolver.resolve(day: try day(2026, 3, 8), hour: 2, minute: 30, timeZoneID: "America/New_York")
        let repeated = ZonedDateResolver.resolve(day: try day(2026, 11, 1), hour: 1, minute: 30, timeZoneID: "America/New_York")
        #expect(gap == .nonexistent)
        #expect(repeated == .ambiguous(try date("2026-11-01T05:30:00Z"), try date("2026-11-01T06:30:00Z")))
        #expect(ZonedDateResolver.resolve(day: try day(2026, 3, 8), hour: 3, minute: 30, timeZoneID: "America/New_York") == .valid(try date("2026-03-08T07:30:00Z")))
    }

    @Test func localDatesAndOffsetsUseTheEventDate() throws {
        let winter = ZonedDateResolver.resolve(day: try day(2026, 1, 15), hour: 20, minute: 0, timeZoneID: "America/Los_Angeles")
        let summer = ZonedDateResolver.resolve(day: try day(2026, 7, 15), hour: 20, minute: 0, timeZoneID: "America/Los_Angeles")
        #expect(winter == .valid(try date("2026-01-16T04:00:00Z")))
        #expect(summer == .valid(try date("2026-07-16T03:00:00Z")))
        let tokyo = try #require(TimeZone(identifier: "Asia/Tokyo"))
        #expect(LocalDay(containing: try date("2026-01-16T04:00:00Z"), in: tokyo) == (try day(2026, 1, 16)))
        #expect(ZonedDateResolver.resolve(day: try day(2026, 1, 15), hour: 24, minute: 0, timeZoneID: "UTC") == .nonexistent)
        #expect(ZonedDateResolver.resolve(day: try day(2026, 1, 15), hour: 10, minute: 0, timeZoneID: "invalid") == .nonexistent)
    }

    @Test func dailyRecurrencePreservesWallTimeAcrossDST() throws {
        let rule = RecurrenceRule(frequency: .daily, end: .count(3))
        let values = try rule.occurrences(start: date("2026-03-07T14:00:00Z"), timeZoneID: "America/New_York")
        #expect(values == [try date("2026-03-07T14:00:00Z"), try date("2026-03-08T13:00:00Z"), try date("2026-03-09T13:00:00Z")])
    }

    @Test func recurrenceSkipsMissingWallTimeAndCountsActualOccurrences() throws {
        let rule = RecurrenceRule(frequency: .daily, end: .count(3))
        let values = try rule.occurrences(start: date("2026-03-07T07:30:00Z"), timeZoneID: "America/New_York")
        #expect(values == [try date("2026-03-07T07:30:00Z"), try date("2026-03-09T06:30:00Z"), try date("2026-03-10T06:30:00Z")])
    }

    @Test func recurrenceSkipsInvalidMonthDaysAndLeapYears() throws {
        let monthly = RecurrenceRule(frequency: .monthly, end: .count(4))
        #expect(try monthly.occurrences(start: date("2026-01-31T09:00:00Z"), timeZoneID: "UTC") == [
            try date("2026-01-31T09:00:00Z"), try date("2026-03-31T09:00:00Z"),
            try date("2026-05-31T09:00:00Z"), try date("2026-07-31T09:00:00Z")])
        let yearly = RecurrenceRule(frequency: .yearly, end: .count(3))
        #expect(try yearly.occurrences(start: date("2024-02-29T09:00:00Z"), timeZoneID: "UTC") == [
            try date("2024-02-29T09:00:00Z"), try date("2028-02-29T09:00:00Z"), try date("2032-02-29T09:00:00Z")])
    }

    @Test func weeklyIntervalUsesMondayWeeksAndExplicitUntil() throws {
        let rule = RecurrenceRule(frequency: .weekly, interval: 2, weekdays: [6, 2, 2], end: .until(try day(2026, 1, 20)))
        #expect(try rule.validated().weekdays == [2, 6])
        #expect(try rule.occurrences(start: date("2026-01-05T09:00:00Z"), timeZoneID: "UTC") == [
            try date("2026-01-05T09:00:00Z"), try date("2026-01-09T09:00:00Z"), try date("2026-01-19T09:00:00Z")])
    }

    @Test func recurrenceBoundsAndEndAreValidated() throws {
        let start = try date("2026-01-01T09:00:00Z")
        #expect(throws: SchedulingError.invalidRecurrence) { try RecurrenceRule(frequency: .daily, interval: 0, end: .count(2)).validated() }
        #expect(throws: SchedulingError.invalidRecurrence) { try RecurrenceRule(frequency: .daily, end: .count(0)).validated() }
        #expect(throws: SchedulingError.invalidRecurrence) { try RecurrenceRule(frequency: .monthly, weekdays: [2], end: .count(2)).validated() }
        #expect(throws: SchedulingError.invalidRecurrence) { try RecurrenceRule(frequency: .daily, end: .until(day(2025, 12, 31))).occurrences(start: start, timeZoneID: "UTC") }
        #expect(throws: SchedulingError.invalidTime) { try RecurrenceRule(frequency: .daily, end: .count(10)).occurrences(start: start, timeZoneID: "UTC", limit: 257) }
        #expect(try RecurrenceRule(frequency: .yearly, interval: 99, end: .count(1000)).occurrences(start: date("9998-01-01T09:00:00Z"), timeZoneID: "UTC").count == 1)
        #expect(try RecurrenceRule(frequency: .daily, end: .count(2)).occurrences(start: date("9999-12-31T09:00:00Z"), timeZoneID: "UTC").count == 1)
    }

    @Test func googleRulesRoundTripOnlyRepresentableRules() throws {
        let rule = RecurrenceRule(frequency: .daily, end: .until(try day(2026, 3, 9)))
        let serialized = try rule.googleRule(start: date("2026-03-07T14:00:00Z"), timeZoneID: "America/New_York")
        #expect(serialized == "RRULE:FREQ=DAILY;INTERVAL=1;UNTIL=20260310T035959Z")
        #expect(RecurrenceRule.parseGoogle([serialized], timeZoneID: "America/New_York") == rule)
        #expect(try rule.googleRule(start: date("2026-03-07T05:00:00Z"), timeZoneID: "America/New_York", allDay: true) == "RRULE:FREQ=DAILY;INTERVAL=1;UNTIL=20260309")
        #expect(RecurrenceRule.parseGoogle(["RRULE:FREQ=WEEKLY;BYDAY=MO,FR;COUNT=5"]) == RecurrenceRule(frequency: .weekly, weekdays: [2, 6], end: .count(5)))
        #expect(RecurrenceRule.parseGoogle(["RRULE:FREQ=MONTHLY;BYDAY=2MO;COUNT=5"]) == nil)
        #expect(RecurrenceRule.parseGoogle(["RRULE:FREQ=DAILY"]) == nil)
        #expect(RecurrenceRule.parseGoogle(["RRULE:FREQ=DAILY;COUNT=5;UNTIL=20260309"]) == nil)
        #expect(RecurrenceRule.parseGoogle(["RRULE:FREQ=DAILY;COUNT=5;COUNT=6"]) == nil)
        #expect(RecurrenceRule.parseGoogle(["RRULE:FREQ=DAILY;COUNT=5", "EXDATE:20260105T090000Z"]) == nil)
        #expect(RecurrenceRule.parseGoogle(["RRULE:FREQ=DAILY;UNTIL=20260309T090000Z"]) == nil)
    }

    @Test func quickAddParsesDurationMidnightAndNamedDates() throws {
        let reference = try date("2026-11-24T20:00:00Z")
        let result = QuickAddParser.parse("Design review tomorrow at 12:15am for 45m", reference: reference, timeZoneID: "Asia/Kolkata")
        #expect(result == .parsed(QuickAddValue(title: "Design review", start: try date("2026-11-25T18:45:00Z"), end: try date("2026-11-25T19:30:00Z"), timeZoneID: "Asia/Kolkata")))
        #expect(QuickAddParser.parse("Review on 2026-12-01 at 23:30 for 2h", reference: reference, timeZoneID: "UTC") == .parsed(QuickAddValue(title: "Review", start: try date("2026-12-01T23:30:00Z"), end: try date("2026-12-02T01:30:00Z"), timeZoneID: "UTC")))
    }

    @Test func quickAddNeverGuessesAmbiguousNumericDateOrDSTFold() throws {
        let reference = try date("2026-01-01T12:00:00Z")
        let result = QuickAddParser.parse("Review on 03/04 at 9am for 1h", reference: reference, timeZoneID: "UTC")
        #expect(result == .ambiguous([
            QuickAddValue(title: "Review", start: try date("2026-03-04T09:00:00Z"), end: try date("2026-03-04T10:00:00Z"), timeZoneID: "UTC"),
            QuickAddValue(title: "Review", start: try date("2026-04-03T09:00:00Z"), end: try date("2026-04-03T10:00:00Z"), timeZoneID: "UTC")]))
        let fold = QuickAddParser.parse("Review on 2026-11-01 at 1:30am for 30m", reference: reference, timeZoneID: "America/New_York")
        guard case .ambiguous(let choices) = fold else { Issue.record("Repeated local time needs a choice"); return }
        #expect(choices.map(\.start) == [try date("2026-11-01T05:30:00Z"), try date("2026-11-01T06:30:00Z")])
    }

    @Test(arguments: ["Review next Tuesday at 9am for 30m", "Review today at 25:00 for 1h", "Review today at 13pm for 1h", "Review on 2026-02-30 at 9am for 1h", "Review today at 9am for 0m", "Review today at 9am for 25h", "Review today at 9am for 30m and invite team", "Review on 2026-03-08 at 2:30am for 30m", "Review on 03/08 at 2:30am for 30m"])
    func quickAddRefusesUnsupportedOrInvalidInput(_ text: String) throws {
        let result = QuickAddParser.parse(text, reference: try date("2026-01-01T12:00:00Z"), timeZoneID: "America/New_York")
        guard case .unsupported = result else { Issue.record("Unsupported input produced a draft"); return }
    }

    private func event(_ id: String, _ start: Date, _ end: Date, cancelled: Bool = false, busy: Bool? = nil) -> CalendarOccurrence {
        CalendarOccurrence(identity: OccurrenceIdentity(sourceID: "source", accountID: "account", calendarID: "calendar", providerEventID: id, originalStart: start), title: id,
                           span: .timed(start: start, end: end, timeZoneID: "UTC"), isCancelled: cancelled, isBusy: busy)
    }

    @Test func conflictRequiresEveryFreshCalendarAndWholeInterval() throws {
        let now = try date("2026-11-24T08:00:00Z")
        let start = try date("2026-12-24T09:00:00Z")
        let end = start.addingTimeInterval(1800)
        let span = EventSpan.timed(start: start, end: end, timeZoneID: "UTC")
        let coverage = ConflictCalendarCoverage(sourceID: "source", calendarID: "calendar", window: LoadedWindow(start: start, end: end), events: [], checkedAt: now)
        #expect(ConflictChecker.check(span: span, expected: ["source:calendar"], coverage: [coverage], now: now).isComplete)
        #expect(ConflictChecker.check(span: span, expected: ["source:calendar", "other:calendar"], coverage: [coverage], now: now).missing == ["other:calendar"])
        #expect(ConflictChecker.check(span: span, expected: ["source:calendar"], coverage: [coverage], now: now.addingTimeInterval(301)).isComplete == false)
        #expect(ConflictChecker.check(span: span, expected: ["source:calendar"], coverage: [coverage], now: now.addingTimeInterval(-1)).isComplete == false)
        #expect(ConflictChecker.check(span: .timed(start: start, end: end.addingTimeInterval(1), timeZoneID: "UTC"), expected: ["source:calendar"], coverage: [coverage], now: now).isComplete == false)
        #expect(ConflictChecker.check(span: span, expected: [], coverage: [coverage], now: now).isComplete == false)
        let failed = ConflictCalendarCoverage(sourceID: "source", calendarID: "calendar", window: coverage.window, events: [], checkedAt: now, error: "offline")
        #expect(ConflictChecker.check(span: span, expected: ["source:calendar"], coverage: [failed], now: now).isComplete == false)
    }

    @Test func conflictIncludesHiddenEventsButIgnoresCancelledFreeAndExcluded() throws {
        let now = try date("2026-11-24T08:00:00Z")
        let start = try date("2026-11-24T09:00:00Z")
        let end = start.addingTimeInterval(1800)
        let hidden = event("hidden", start.addingTimeInterval(60), end)
        let cancelled = event("cancelled", start, end, cancelled: true)
        let free = event("free", start, end, busy: false)
        let adjacent = event("adjacent", end, end.addingTimeInterval(1800))
        let edited = event("edited", start, end)
        let coverage = ConflictCalendarCoverage(sourceID: "source", calendarID: "calendar", window: LoadedWindow(start: start, end: end.addingTimeInterval(7200)), events: [hidden, cancelled, free, adjacent, edited], checkedAt: now)
        let report = ConflictChecker.check(span: .timed(start: start, end: end, timeZoneID: "UTC"), expected: ["source:calendar"], coverage: [coverage], now: now, excluding: edited.identity)
        #expect(report.isComplete)
        #expect(report.overlaps.map(\.id) == [hidden.id])
        #expect(report.alternatives == [end.addingTimeInterval(1800), end.addingTimeInterval(2700), end.addingTimeInterval(3600)])
    }

    @Test func alternativesStayInsideCommonFreshCoverage() throws {
        let now = try date("2026-11-24T08:00:00Z")
        let start = try date("2026-11-24T09:00:00Z")
        let end = start.addingTimeInterval(1800)
        let blocker = event("busy", start, end)
        let first = ConflictCalendarCoverage(sourceID: "source", calendarID: "calendar", window: LoadedWindow(start: start, end: end.addingTimeInterval(7200)), events: [blocker], checkedAt: now)
        let second = ConflictCalendarCoverage(sourceID: "other", calendarID: "calendar", window: LoadedWindow(start: start, end: end.addingTimeInterval(1800)), events: [], checkedAt: now)
        let report = ConflictChecker.check(span: .timed(start: start, end: end, timeZoneID: "UTC"), expected: ["source:calendar", "other:calendar"], coverage: [first, second], now: now)
        #expect(report.alternatives == [end])
        let stale = ConflictCalendarCoverage(sourceID: "other", calendarID: "calendar", window: second.window, events: [], checkedAt: now.addingTimeInterval(-301))
        #expect(ConflictChecker.check(span: .timed(start: start, end: end, timeZoneID: "UTC"), expected: ["source:calendar", "other:calendar"], coverage: [first, stale], now: now).alternatives.isEmpty)
    }

    @Test func conflictTreatsAllDayEndAsExclusiveAcrossDST() throws {
        let span = EventSpan.allDay(start: try day(2026, 3, 7), exclusiveEnd: try day(2026, 3, 9), timeZoneID: "America/New_York")
        #expect(span.start == (try date("2026-03-07T05:00:00Z")))
        #expect(span.end == (try date("2026-03-09T04:00:00Z")))
        let inside = event("inside", try date("2026-03-09T03:00:00Z"), try date("2026-03-09T04:00:00Z"))
        let outside = event("exclusive end", try date("2026-03-09T04:00:00Z"), try date("2026-03-09T05:00:00Z"))
        let now = try date("2026-03-06T00:00:00Z")
        let coverage = ConflictCalendarCoverage(sourceID: "source", calendarID: "calendar", window: LoadedWindow(start: try #require(span.start), end: try #require(span.end)), events: [inside, outside], checkedAt: now)
        let report = ConflictChecker.check(span: span, expected: ["source:calendar"], coverage: [coverage], now: now)
        #expect(report.overlaps.map(\.id) == [inside.id])
        #expect(report.alternatives.isEmpty)
    }

    @Test func adjoiningCoverageCanConfirmButGapsCannot() throws {
        let now = try date("2026-11-24T08:00:00Z")
        let start = try date("2026-11-24T09:00:00Z")
        let middle = start.addingTimeInterval(900)
        let end = start.addingTimeInterval(1800)
        let first = ConflictCalendarCoverage(sourceID: "source", calendarID: "calendar", window: LoadedWindow(start: start, end: middle), events: [], checkedAt: now)
        let second = ConflictCalendarCoverage(sourceID: "source", calendarID: "calendar", window: LoadedWindow(start: middle, end: end), events: [], checkedAt: now)
        let span = EventSpan.timed(start: start, end: end, timeZoneID: "UTC")
        #expect(ConflictChecker.check(span: span, expected: ["source:calendar"], coverage: [first, second], now: now).isComplete)
        let gap = ConflictCalendarCoverage(sourceID: "source", calendarID: "calendar", window: LoadedWindow(start: middle.addingTimeInterval(1), end: end), events: [], checkedAt: now)
        #expect(ConflictChecker.check(span: span, expected: ["source:calendar"], coverage: [first, gap], now: now).isComplete == false)
    }
}
