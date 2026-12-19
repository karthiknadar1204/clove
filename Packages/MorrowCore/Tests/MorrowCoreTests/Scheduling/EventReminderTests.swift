import Foundation
import Testing
import MorrowCore

struct EventReminderTests {
    @Test func timedOffsetsUseElapsedMinutesAndRespectOff() throws {
        let start = try Date("2026-03-08T07:05:00Z", strategy: .iso8601)
        let span = EventSpan.timed(start: start, end: start.addingTimeInterval(1800), timeZoneID: "America/New_York")
        #expect(EventReminder.minutesBefore(0).fireDate(for: span) == start)
        #expect(EventReminder.minutesBefore(15).fireDate(for: span) == start.addingTimeInterval(-900))
        #expect(EventReminder.minutesBefore(1440).fireDate(for: span) == start.addingTimeInterval(-86_400))
        #expect(EventReminder.minutesBefore(-1).fireDate(for: span) == nil)
        #expect(EventReminder.minutesBefore(1441).fireDate(for: span) == nil)
        #expect(EventReminder.day(daysBefore: 0, hour: 9, minute: 0).fireDate(for: span) == nil)
        #expect(EventReminder.off.fireDate(for: span) == nil)
    }

    @Test func allDayAlertsFollowTheFirstLocalDayAcrossClockChanges() throws {
        let span = EventSpan.allDay(start: try LocalDay(year: 2026, month: 3, day: 9),
                                    exclusiveEnd: try LocalDay(year: 2026, month: 3, day: 12),
                                    timeZoneID: "America/New_York")
        let sameDay = EventReminder.day(daysBefore: 0, hour: 9, minute: 25)
        let earlier = EventReminder.day(daysBefore: 2, hour: 9, minute: 25)
        #expect(sameDay.fireDate(for: span) == (try Date("2026-03-09T13:25:00Z", strategy: .iso8601)))
        #expect(earlier.fireDate(for: span) == (try Date("2026-03-07T14:25:00Z", strategy: .iso8601)))
        #expect(EventReminder.day(daysBefore: 1, hour: 2, minute: 30).fireDate(for: span) == nil)
        #expect(EventReminder.day(daysBefore: 8, hour: 9, minute: 0).fireDate(for: span) == nil)
        #expect(EventReminder.day(daysBefore: 0, hour: 24, minute: 0).fireDate(for: span) == nil)
        #expect(EventReminder.day(daysBefore: 0, hour: 0, minute: 60).fireDate(for: span) == nil)
        #expect(EventReminder.minutesBefore(15).fireDate(for: span) == nil)
        #expect(EventReminder.off.fireDate(for: span) == nil)
    }

    @Test func repeatedAlertTimeFiresAtTheFirstOccurrence() throws {
        let span = EventSpan.allDay(start: try LocalDay(year: 2026, month: 11, day: 1),
                                    exclusiveEnd: try LocalDay(year: 2026, month: 11, day: 2),
                                    timeZoneID: "America/New_York")
        let alert = EventReminder.day(daysBefore: 0, hour: 1, minute: 30)
        #expect(alert.fireDate(for: span) == (try Date("2026-11-01T05:30:00Z", strategy: .iso8601)))
    }

    @Test func successfulGoogleOperationsReplayAfterReconnectAndRestart() async throws {
        let local = try LocalFixture()
        defer { local.cleanup() }
        let store = try await local.open()
        let primary = ProviderCalendar(id: "primary", name: "Work", accessRole: "owner")
        let other = ProviderCalendar(id: "other", name: "Home", accessRole: "owner")
        var account = ProviderConnection(subject: "host", email: "host@example.test", credentialReference: "initial",
                                         scopes: GoogleScopes.required.union([GoogleScopes.ownedEvents]),
                                         calendars: [primary, other], selectedCalendarIDs: [primary.id, other.id])
        try await store.commitProviderConnection(account, replacing: nil)
        var draft = schedulingDraft(connectionID: account.id, scope: .series,
                                    recurrenceRules: ["RRULE:FREQ=DAILY;COUNT=3"])
        draft.scheduling?.localReminder = .minutesBefore(15)
        var create = GoogleCreationOperation(connection: account, kind: .event, draft: try draft.validated())
        create.state = .succeeded
        try await store.saveGoogleOperation(create)

        try await store.disconnectProvider(account)
        let disconnected = try await store.providerConnections()
        let previous = try #require(disconnected.first)
        account.credentialReference = "reconnected"
        try await store.commitProviderConnection(account, replacing: previous)
        let reopened = try await local.open()
        let connections = try await reopened.providerConnections()
        let current = try #require(connections.first)
        #expect(current.credentialReference != create.credentialReference)

        let seriesID = try #require(create.eventID)
        var instance = try schedulingRecord(id: seriesID + "_20261124T100000Z")
        instance.recurringEventId = seriesID
        instance.originalStartTime = instance.start
        let first = try #require(instance.occurrence(connection: current, calendar: primary))
        let otherCalendar = try #require(instance.occurrence(connection: current, calendar: other))
        var next = instance
        next.id = seriesID + "_20261125T100000Z"
        next.start = .init(dateTime: "2026-11-25T10:00:00Z", timeZone: "UTC")
        next.end = .init(dateTime: "2026-11-25T10:30:00Z", timeZone: "UTC")
        next.originalStartTime = next.start
        let second = try #require(next.occurrence(connection: current, calendar: primary))

        var index = try await replay(local)
        #expect(index.reminder(for: [first]) == .minutesBefore(15))
        #expect(index.reminder(for: [otherCalendar]) == nil)

        var edits = schedulingDraft(connectionID: current.id)
        edits.scheduling?.localReminder = .off
        var edit = GoogleCreationOperation(connection: current, kind: .edit, draft: edits, editing: instance)
        try await reopened.saveGoogleOperation(edit)
        index = try await replay(local)
        #expect(index.reminder(for: [first]) == .minutesBefore(15))
        edit.state = .succeeded
        try await reopened.saveGoogleOperation(edit)
        index = try await replay(local)
        #expect(index.reminder(for: [first]) == .off)
        #expect(index.reminder(for: [second]) == .minutesBefore(15))

        var delete = GoogleCreationOperation(connection: current, kind: .delete, draft: draft,
                                             editing: try schedulingRecord(id: seriesID))
        delete.state = .succeeded
        try await reopened.saveGoogleOperation(delete)
        index = try await replay(local)
        #expect(index.reminder(for: [second]) == .off)
    }

    @Test func nativeOccurrenceEditsUseTheOriginalCalendarDayAndRespectTheSeries() throws {
        func occurrence(day: Int, zone: TimeZone) throws -> CalendarOccurrence {
            let date = try LocalDay(year: 2026, month: 12, day: day)
            let identity = OccurrenceIdentity(sourceID: "eventkit/local", accountID: "local", calendarID: "work",
                                              providerEventID: "series", originalStart: try #require(date.date(in: zone)),
                                              originalDay: date)
            let span = EventSpan.allDay(start: date, exclusiveEnd: try #require(date.adding(days: 1)), timeZoneID: zone.identifier)
            return CalendarOccurrence(identity: identity, title: "Holiday", span: span, isRecurring: true)
        }
        let first = try occurrence(day: 25, zone: .gmt)
        let shifted = try occurrence(day: 25, zone: #require(TimeZone(identifier: "Asia/Kolkata")))
        let next = try occurrence(day: 26, zone: .gmt)
        let series = EventReminder.day(daysBefore: 0, hour: 9, minute: 0)
        var index = EventReminderIndex()
        index.applyNative(identity: first.identity, singleInstance: false, rule: series, deleted: false)
        index.applyNative(identity: first.identity, singleInstance: true, rule: .off, deleted: false)
        #expect(index.reminder(for: [shifted]) == .off)
        #expect(index.reminder(for: [next]) == series)
        index.applyNative(identity: first.identity, singleInstance: true, rule: nil, deleted: false)
        #expect(index.reminder(for: [first]) == nil)
        index.applyNative(identity: first.identity, singleInstance: true, rule: nil, deleted: true)
        #expect(index.reminder(for: [first]) == .off)
        index.applyNative(identity: first.identity, singleInstance: false, rule: nil, deleted: true)
        #expect(index.reminder(for: [next]) == .off)
    }

    private func replay(_ local: LocalFixture) async throws -> EventReminderIndex {
        let store = try await local.open()
        var index = EventReminderIndex()
        for operation in try await store.googleOperations().reversed() { index.apply(operation) }
        return index
    }
}
