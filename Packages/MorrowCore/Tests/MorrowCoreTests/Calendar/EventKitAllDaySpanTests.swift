import Foundation
import Testing
@testable import MorrowCore

struct EventKitAllDaySpanTests {
    @Test func oneDayReturnedAt235959RemainsVisible() throws {
        let day = try LocalDay(year: 2027, month: 2, day: 17)
        let end = try #require(day.adding(days: 1))
        let zone = try #require(TimeZone(identifier: "Asia/Kolkata"))
        let start = try #require(day.date(in: zone))
        let last = try #require(end.date(in: zone)).addingTimeInterval(-1)
        let span = try #require(EventKitAllDaySpan.make(start: start, inclusiveEnd: last, timeZoneID: zone.identifier))
        #expect(span == .allDay(start: day, exclusiveEnd: end, timeZoneID: zone.identifier))
        #expect(span.overlaps(day: day, in: zone))
        #expect(span.overlaps(day: end, in: zone) == false)
    }

    @Test func multiDayRangeIncludesItsLastDisplayedDay() throws {
        let first = try LocalDay(year: 2027, month: 2, day: 17)
        let last = try LocalDay(year: 2027, month: 2, day: 18)
        let end = try LocalDay(year: 2027, month: 2, day: 19)
        let zone = try #require(TimeZone(identifier: "Asia/Kolkata"))
        let firstDate = try #require(first.date(in: zone))
        let endDate = try #require(end.date(in: zone))
        let span = try #require(EventKitAllDaySpan.make(start: firstDate,
            inclusiveEnd: endDate.addingTimeInterval(-1), timeZoneID: zone.identifier))
        #expect(span.overlaps(day: first, in: zone))
        #expect(span.overlaps(day: last, in: zone))
        #expect(span.overlaps(day: end, in: zone) == false)
    }

    @Test func daylightSavingDayUsesCalendarDatesInsteadOfTwentyFourHours() throws {
        let first = try LocalDay(year: 2027, month: 3, day: 14)
        let end = try #require(first.adding(days: 1))
        let zone = try #require(TimeZone(identifier: "America/New_York"))
        let firstDate = try #require(first.date(in: zone))
        let endDate = try #require(end.date(in: zone))
        let span = try #require(EventKitAllDaySpan.make(start: firstDate,
            inclusiveEnd: endDate.addingTimeInterval(-1), timeZoneID: zone.identifier))
        #expect(span == .allDay(start: first, exclusiveEnd: end, timeZoneID: zone.identifier))
        let actualEnd = try #require(span.end)
        let actualStart = try #require(span.start)
        #expect(actualEnd.timeIntervalSince(actualStart) == 23 * 3600)
    }
}
