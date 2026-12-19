import Foundation
import Testing
import MorrowCore

struct CalendarSyncSummaryTests {
    @Test func initialReadFailureFollowsGoogleCalendarSelection() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = try await LocalStore.open(directory: directory)
        let generation = await store.beginRefresh()
        let now = Date.now
        var connection = ProviderConnection(id: "one", subject: "subject", email: "one@example.test",
                                            credentialReference: "one", scopes: GoogleScopes.required,
                                            calendars: [ProviderCalendar(id: "primary", name: "Main")],
                                            selectedCalendarIDs: ["primary"])
        let source = GoogleCalendarIdentity.sourceID(connectionID: connection.id, calendarID: "primary")
        try await store.recordFailure(sourceID: source, category: .calendarReadFailed, generation: generation, now: now)
        let state = try await store.state()
        let selected = GoogleAgenda.visibleState(state, applePermission: false, connections: [connection], associations: [])
        #expect(CalendarSyncSummary(visible: selected, now: now).unavailableCount == 1)
        connection.selectedCalendarIDs = []
        let hidden = GoogleAgenda.visibleState(state, applePermission: false, connections: [connection], associations: [])
        #expect(CalendarSyncSummary(visible: hidden, now: now).isEmpty)
    }

    @Test func selectedCalendarsAreGroupedByConnectionAndRecoverAfterRefresh() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = try await LocalStore.open(directory: directory)
        let now = Date.now
        let generation = await store.beginRefresh()
        for (account, calendar, age) in [("one", "a", 7200), ("one", "b", 8100), ("two", "c", 90)] {
            let source = GoogleCalendarIdentity.sourceID(connectionID: account, calendarID: calendar)
            let entry = SourceCalendar(id: calendar, sourceID: source, accountID: account, name: calendar,
                                       sourceName: "Shared label", allowsModifications: false)
            let snapshot = SourceSnapshot(sourceID: source, sourceName: entry.sourceName, accountID: account,
                                          calendars: [entry], events: [], windows: [LoadedWindow(start: now, end: now.addingTimeInterval(86400))],
                                          lastSuccess: now.addingTimeInterval(-Double(age)))
            try await store.apply(snapshot, generation: generation)
            if account == "two" { try await store.recordFailure(sourceID: source, category: .calendarReadFailed, generation: generation, now: now) }
        }
        let status = CalendarSyncSummary(visible: try await store.state(), now: now)
        #expect(status.accounts.map(\.calendarCount) == [2, 1])
        #expect(status.accounts.first?.oldestSuccess == now.addingTimeInterval(-8100))
        #expect(status.unavailableCount == 0)

        let source = GoogleCalendarIdentity.sourceID(connectionID: "two", calendarID: "c")
        try await store.setSelected(sourceID: source, calendarID: "c", selected: false)
        let refresh = await store.beginRefresh()
        for var snapshot in try await store.state().snapshots where snapshot.accountID == "one" {
            snapshot.lastSuccess = now
            try await store.apply(snapshot, generation: refresh)
        }
        #expect(CalendarSyncSummary(visible: try await store.state(), now: now).isEmpty)
        try await store.recordFailure(sourceID: "unread", category: .permissionDenied, generation: refresh, now: now)
        let failure = CalendarSyncSummary(visible: try await store.state(), now: now)
        #expect(failure.unavailableCount == 1)
        #expect(failure.accounts.isEmpty)
        let hidden = GoogleAgenda.visibleState(try await store.state(), applePermission: false, connections: [], associations: [])
        #expect(CalendarSyncSummary(visible: hidden, now: now).isEmpty)
    }
}
