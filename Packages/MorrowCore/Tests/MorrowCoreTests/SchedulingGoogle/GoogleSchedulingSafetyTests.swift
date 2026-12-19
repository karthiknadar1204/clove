import Foundation
import Testing
@testable import MorrowCore

struct GoogleSchedulingSafetyTests {
    @Test(arguments: [SchedulingConference.none, .googleMeet])
    func aSeriesEditCannotReplaceAnUnrecognizedConference(_ conference: SchedulingConference) throws {
        var event = try schedulingRecord()
        event.hangoutLink = nil
        event.conferenceData = .init(entryPoints: [.init(entryPointType: "video", uri: "https://conference.example.test/room")],
                                     createRequest: nil)
        let rules = ["RRULE:FREQ=DAILY;COUNT=3"]
        event.recurrence = rules
        let fields = try #require(schedulingDraft(conference: conference, scope: .series, recurrenceRules: rules).scheduling)
        #expect(throws: ProviderError.unsupported) {
            try event.validateSchedulingEdit(fields, calendarZone: "UTC")
        }
    }

    @Test func anUnresolvedConferenceIsProtectedUntilGoogleReturnsAMeetLink() throws {
        var event = try schedulingRecord()
        event.hangoutLink = nil
        let fields = try #require(schedulingDraft().scheduling)
        try event.validateSchedulingEdit(fields, calendarZone: "UTC")
        event.conferenceData = .init(entryPoints: nil, createRequest: .init(status: .init(statusCode: "pending")))
        #expect(throws: ProviderError.unsupported) {
            try event.validateSchedulingEdit(fields, calendarZone: "UTC")
        }
        event.conferenceData?.entryPoints = [.init(entryPointType: "video", uri: "https://meet.google.com/abc-defg-hij")]
        try event.validateSchedulingEdit(fields, calendarZone: "UTC")
    }

    @Test(arguments: [(" ", 0, SchedulingEditScope.occurrence), ("Conference", 21, .series)])
    func cancellationKeepsTheReviewedScopeWithoutRevalidatingCreationFields(title: String, guests: Int, scope: SchedulingEditScope) throws {
        let span = try #require(schedulingDraft().scheduling?.span)
        let event = SchedulingDraft(destination: .google(connectionID: "owner", calendarID: "team"),
                                    title: title, span: span, guests: (0..<guests).map { "invitee\($0)@example.test" },
                                    invitationsConfirmed: true)
        #expect(throws: SchedulingError.invalidDraft) { try event.validated() }
        let request = try GoogleEventDraft.cancellation(of: event, scope: scope, notifyGuests: true)
        let restored = try JSONDecoder().decode(GoogleEventDraft.self, from: JSONEncoder().encode(request))
        #expect(restored.connectionID == "owner")
        #expect(restored.calendarID == "team")
        #expect(restored.scheduling?.scope == scope)
        #expect(restored.scheduling?.span == span)
        #expect(restored.title == (title == " " ? "Untitled event" : title))
        #expect(restored.guests.isEmpty)
        #expect(restored.invitationsConfirmed)
        #expect(restored.scheduling?.replaceGuests == false)
    }

    @Test func cancellationRequiresAGoogleDestinationAndAnExistingTimeRange() throws {
        var event = SchedulingDraft(destination: .eventKit(calendarID: "local"), span: try #require(schedulingDraft().scheduling?.span))
        #expect(throws: ProviderError.invalidEvent) {
            try GoogleEventDraft.cancellation(of: event, scope: .occurrence, notifyGuests: true)
        }
        event.destination = .google(connectionID: "owner", calendarID: "team")
        event.span = .timed(start: .distantFuture, end: .distantPast, timeZoneID: "UTC")
        #expect(throws: ProviderError.invalidEvent) {
            try GoogleEventDraft.cancellation(of: event, scope: .occurrence, notifyGuests: true)
        }
    }

    @Test(arguments: [false, true])
    func aTimeZoneChangeKeepsTheLastIncludedDayOfTheSeries(allDay: Bool) throws {
        let kolkata = try #require(TimeZone(identifier: "Asia/Kolkata"))
        let newYork = try #require(TimeZone(identifier: "America/New_York"))
        let first = try LocalDay(year: 2026, month: 12, day: 22)
        let end = try LocalDay(year: 2026, month: 12, day: 23)
        let last = try LocalDay(year: 2026, month: 12, day: 25)
        let dates = ZonedDateResolver.calendarDates(start: try #require(first.date(in: kolkata)),
                                                     end: try #require(end.date(in: kolkata)),
                                                     repeatUntil: try #require(last.date(in: kolkata)),
                                                     from: kolkata, to: newYork)
        #expect(LocalDay(containing: dates.start, in: newYork) == first)
        #expect(LocalDay(containing: dates.end, in: newYork) == end)
        let rule = RecurrenceRule(frequency: .daily, end: .until(LocalDay(containing: dates.repeatUntil, in: newYork)))
        let wire = try rule.googleRule(start: dates.start, timeZoneID: newYork.identifier, allDay: allDay)
        #expect(wire.hasSuffix(allDay ? "UNTIL=20261225" : "UNTIL=20261226T045959Z"))
        let restored = try #require(RecurrenceRule.parseGoogle([wire], timeZoneID: newYork.identifier))
        let occurrences = try restored.occurrences(start: dates.start, timeZoneID: newYork.identifier)
        #expect(occurrences.count == 4)
        #expect(occurrences.last == last.date(in: newYork))
    }
}
