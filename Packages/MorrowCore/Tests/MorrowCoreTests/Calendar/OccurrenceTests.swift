import Foundation
import Testing
@testable import MorrowCore

struct OccurrenceTests {
    @Test func sameTitleAndTimeAreNotProofOfDuplication() throws {
        let first = try LocalFixture.event(id: "one", title: "Same title")
        let second = try LocalFixture.event(id: "two", title: "Same title")
        #expect(CanonicalOccurrence.merge([first, second]).count == 2)
        #expect(CanonicalOccurrence.merge([first, first]).count == 1)
    }
    @Test func confirmedIdentityMergesAndRetainsWritableSource() throws {
        var readOnly = try LocalFixture.event(source: "direct")
        var writable = try LocalFixture.event(source: "eventkit", canEdit: true)
        let proof = ProviderOccurrenceIdentity(provider: "verified-provider", account: "same-account", calendar: "same-calendar", event: "same-event", originalStart: LocalFixture.now)
        readOnly.reliableIdentity = proof; writable.reliableIdentity = proof
        let merged = try #require(CanonicalOccurrence.merge([readOnly, writable]).first)
        #expect(merged.records.count == 2)
        #expect(merged.writableIdentity == writable.identity)
    }
    @Test func differentAccountsNeverMergeByProviderEventID() throws {
        var one = try LocalFixture.event(source: "one")
        var two = try LocalFixture.event(source: "two")
        one.reliableIdentity = ProviderOccurrenceIdentity(provider: "provider", account: "one", calendar: "calendar", event: "same-id", originalStart: LocalFixture.now)
        two.reliableIdentity = ProviderOccurrenceIdentity(provider: "provider", account: "two", calendar: "calendar", event: "same-id", originalStart: LocalFixture.now)
        #expect(CanonicalOccurrence.merge([one, two]).count == 2)
    }
    @Test func recurringOccurrencesKeepTheirOriginalAnchorAfterAnEdit() throws {
        let original = try LocalFixture.event()
        var moved = original
        moved.span = .timed(start: LocalFixture.now.addingTimeInterval(3600), end: LocalFixture.now.addingTimeInterval(7200), timeZoneID: "UTC")
        let otherOccurrence = try LocalFixture.event(start: LocalFixture.now.addingTimeInterval(86400))
        #expect(original.id == moved.id)
        #expect(CanonicalOccurrence.merge([moved, otherOccurrence]).count == 2)
    }
    @Test func allDayUsesExclusiveDateEndAcrossDST() throws {
        let first = try LocalDay(year: 2026, month: 3, day: 7)
        let end = try LocalDay(year: 2026, month: 3, day: 10)
        let span = EventSpan.allDay(start: first, exclusiveEnd: end, timeZoneID: "America/New_York")
        let zone = try #require(TimeZone(identifier: "America/New_York"))
        #expect(span.overlaps(day: first, in: zone))
        #expect(span.overlaps(day: try LocalDay(year: 2026, month: 3, day: 9), in: zone))
        #expect(!span.overlaps(day: end, in: zone))
        #expect(end.adding(days: -1) == (try LocalDay(year: 2026, month: 3, day: 9)))
    }
    @Test func allDayAndHiddenOrUnselectedEventsCannotBeTheNextCall() throws {
        let first = try LocalDay(year: 2026, month: 11, day: 18)
        var allDay = try LocalFixture.event(id: "all-day")
        allDay.span = .allDay(start: first, exclusiveEnd: try LocalDay(year: 2026, month: 11, day: 21), timeZoneID: "UTC")
        let next = try LocalFixture.event(id: "next", start: LocalFixture.now.addingTimeInterval(3600))
        var state = LocalState(snapshots: [try LocalFixture.snapshot(events: [allDay, next])])
        #expect(AgendaProjection(state: state).nextCall(now: LocalFixture.now)?.primary.id == next.id)
        state.hidden = [next.id]
        #expect(AgendaProjection(state: state).nextCall(now: LocalFixture.now) == nil)
        state.hidden = []; state.snapshots[0].calendars[0].isSelected = false
        #expect(state.visible.isEmpty)
    }
    @Test func aFarFutureMonthUsesTwoBoundedWindows() {
        let windows = LoadedWindow.windows(now: LocalFixture.now, month: CalendarMonth(year: 2032, month: 1))
        #expect(windows.count == 2)
        #expect(windows.reduce(0) { $0 + $1.end.timeIntervalSince($1.start) } < 90 * 86400)
    }
    @Test func searchIsLocalAndRespectsHiddenOccurrences() throws {
        let meeting = try LocalFixture.event(title: "Quarterly review")
        var state = LocalState(snapshots: [try LocalFixture.snapshot(events: [meeting])])
        #expect(AgendaProjection(state: state).search("QUARTERLY").count == 1)
        #expect(AgendaProjection(state: state).search("absent").isEmpty)
        state.hidden = [meeting.id]
        #expect(AgendaProjection(state: state).search("review").isEmpty)
    }
    @Test func malformedDateOnlyPayloadIsRejected() throws {
        #expect(throws: LocalDataError.invalidDate) { try LocalDay(year: 2026, month: 2, day: 30) }
        #expect(throws: LocalDataError.invalidDate) { try JSONDecoder().decode(LocalDay.self, from: Data("{\"year\":2026,\"month\":2,\"day\":30}".utf8)) }
    }
}
