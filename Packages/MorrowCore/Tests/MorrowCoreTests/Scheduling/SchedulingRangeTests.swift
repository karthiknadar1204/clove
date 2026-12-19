import Foundation
import Testing
import MorrowCore

struct SchedulingRangeTests {
    private let newYork = "America/New_York"

    @Test(arguments: [
        ("09:00", "09:30", 0, "30 minutes"),
        ("23:59", "00:00", 1, "1 minute"),
        ("22:00", "23:01", 1, "1 day, 1 hour, 1 minute"),
        ("09:00", "18:00", 2, "2 days, 9 hours"),
        ("09:00", "09:00", 7, "7 days")
    ])
    func independentTimesProduceElapsedDuration(_ example: (String, String, Int, String)) throws {
        let (start, end, offset, label) = example
        let day = try LocalDay(year: 2026, month: 12, day: 25)
        let last = try #require(day.adding(days: offset))
        let range = SchedulingRange(startDay: day, endDay: last, startClock: start, endClock: end,
                                    timeZoneID: "Asia/Kolkata", allDay: false, chosenStart: nil, chosenEnd: nil)
        let span = try #require(range.span)
        #expect(range.issue == nil)
        #expect(span.isAllDay == false)
        #expect(SchedulingRange.durationLabel(for: span) == label)
    }

    @Test(arguments: [
        ("12:", "12:30", 0, "start time"),
        ("12:00", "24:00", 0, "end time"),
        ("12:00", "12:00", 0, "later"),
        ("12:00", "11:59", 0, "later"),
        ("12:00", "12:30", -1, "before"),
        ("12:00", "12:01", 7, "7 days")
    ])
    func invalidRangesProvideGuidance(_ example: (String, String, Int, String)) throws {
        let (start, end, offset, expected) = example
        let first = try LocalDay(year: 2026, month: 12, day: 25)
        let last = try #require(first.adding(days: offset))
        let range = SchedulingRange(startDay: first, endDay: last, startClock: start, endClock: end,
                                    timeZoneID: "UTC", allDay: false, chosenStart: nil, chosenEnd: nil)
        #expect(range.span == nil)
        #expect(range.issue?.contains(expected) == true)
    }

    @Test func missingStartAndEndAreIdentifiedSeparatelyAndActualDurationUsesTheOffset() throws {
        let day = try LocalDay(year: 2026, month: 3, day: 8)
        func interval(_ start: String, _ end: String) -> SchedulingRange {
            SchedulingRange(startDay: day, endDay: day, startClock: start, endClock: end,
                            timeZoneID: newYork, allDay: false, chosenStart: nil, chosenEnd: nil)
        }
        let gapStart = interval("02:00", "03:30")
        let gapEnd = interval("01:30", "02:30")
        #expect(gapStart.span == nil)
        #expect(gapEnd.span == nil)
        #expect(gapStart.issue?.contains("start time is skipped") == true)
        #expect(gapEnd.issue?.contains("end time is skipped") == true)
        let span = try #require(interval("01:30", "03:30").span)
        #expect(SchedulingRange.durationLabel(for: span) == "1 hour")
    }

    @Test func bothRepeatedTimesNeedAnExplicitChoiceAndCompareAbsoluteInstants() throws {
        let day = try LocalDay(year: 2026, month: 11, day: 1)
        func interval(_ first: Date?, _ last: Date?) -> SchedulingRange {
            SchedulingRange(startDay: day, endDay: day, startClock: "01:45", endClock: "01:15",
                            timeZoneID: newYork, allDay: false, chosenStart: first, chosenEnd: last)
        }
        let pending = interval(nil, nil)
        #expect(pending.span == nil)
        #expect(pending.issue?.contains("start time occurs twice") == true)
        try #require(pending.ambiguousStarts.count == 2 && pending.ambiguousEnds.count == 2)
        let first = pending.ambiguousStarts[0]
        let last = pending.ambiguousEnds[1]
        #expect(interval(first, nil).issue?.contains("end time occurs twice") == true)
        #expect(interval(first, first).span == nil)
        #expect(interval(first, pending.ambiguousEnds[0]).span == nil)
        let chosen = interval(first, last)
        #expect(chosen.ambiguousStarts == pending.ambiguousStarts)
        #expect(chosen.ambiguousEnds == pending.ambiguousEnds)
        let span = try #require(chosen.span)
        #expect(SchedulingRange.durationLabel(for: span) == "30 minutes")
    }

    @Test(arguments: [(3, 8, 1, "1 day"), (3, 7, 3, "3 days"), (10, 15, 31, "31 days")])
    func allDayUsesInclusiveDatesAcrossClockChanges(_ example: (Int, Int, Int, String)) throws {
        let (month, day, count, label) = example
        let first = try LocalDay(year: 2026, month: month, day: day)
        let last = try #require(first.adding(days: count - 1))
        let exclusive = try #require(first.adding(days: count))
        let range = SchedulingRange(startDay: first, endDay: last, startClock: "", endClock: "0",
                                    timeZoneID: newYork, allDay: true, chosenStart: nil, chosenEnd: nil)
        let span = try #require(range.span)
        #expect(span == .allDay(start: first, exclusiveEnd: exclusive, timeZoneID: newYork))
        #expect(SchedulingRange.durationLabel(for: span) == label)
        let draft = SchedulingDraft(destination: .google(connectionID: "test", calendarID: "test"),
                                    title: "Trip", span: span)
        #expect(try draft.validated().span == span)
        let google = GoogleEventDraft(connectionID: "test", calendarID: "test", title: draft.title,
                                      start: try #require(span.start), end: try #require(span.end),
                                      timeZoneID: newYork, scheduling: GoogleScheduleFields(span: span))
        #expect(try google.validated().scheduling?.span == span)
    }

    @Test(arguments: [-1, 31])
    func allDayRejectsReversedAndExcessiveRanges(offset: Int) throws {
        let first = try LocalDay(year: 2026, month: 3, day: 2)
        let last = try #require(first.adding(days: offset))
        let range = SchedulingRange(startDay: first, endDay: last, startClock: "", endClock: "",
                                    timeZoneID: newYork, allDay: true, chosenStart: nil, chosenEnd: nil)
        #expect(range.span == nil)
        #expect(range.issue != nil)
    }

    @Test func googleAndSchedulingDraftsPreserveTheirTimedLimits() throws {
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        let end = start.addingTimeInterval(31 * 86_400)
        let span = EventSpan.timed(start: start, end: end, timeZoneID: "UTC")
        var google = GoogleEventDraft(connectionID: "test", calendarID: "test", title: "Trip",
                                      start: start, end: end, timeZoneID: "UTC")
        #expect(throws: ProviderError.invalidEvent) { try google.validated() }
        google.scheduling = GoogleScheduleFields(span: span)
        #expect(try google.validated().scheduling?.span == span)
        var draft = SchedulingDraft(destination: .google(connectionID: "test", calendarID: "test"),
                                    title: google.title, span: span)
        #expect(try draft.validated().span == span)
        google.end = end.addingTimeInterval(60)
        draft.span = .timed(start: start, end: google.end, timeZoneID: "UTC")
        google.scheduling?.span = draft.span
        #expect(throws: ProviderError.invalidEvent) { try google.validated() }
        #expect(throws: SchedulingError.invalidDraft) { try draft.validated() }
    }
}
