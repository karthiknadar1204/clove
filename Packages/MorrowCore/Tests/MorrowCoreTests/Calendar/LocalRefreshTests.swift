import Foundation
import Testing
@testable import MorrowCore

struct LocalRefreshTests {
    @Test func googleSyncBeforeFirstAppleReadDoesNotDisableLocalCalendars() async throws {
        let fixture = try LocalFixture()
        defer { fixture.cleanup() }
        let store = try await fixture.open()
        let generation = await store.beginRefresh()
        let googleID = GoogleCalendarIdentity.sourceID(connectionID: "work", calendarID: "calendar")
        try await store.apply(LocalFixture.snapshot(source: googleID), generation: generation)
        let firstRead = try await LocalCalendarSelection(state: store.state())
        #expect(firstRead.sourceIDs.isEmpty)
        #expect(firstRead.selectedKeys == nil)

        let appleID = "eventkit/personal"
        try await store.apply(LocalFixture.snapshot(source: appleID), generation: generation)
        let selected = try await LocalCalendarSelection(state: store.state())
        #expect(selected.sourceIDs == [appleID])
        #expect(selected.selectedKeys == [appleID + ":calendar"])

        try await store.setSelected(sourceID: appleID, calendarID: "calendar", selected: false)
        let reopened = try await fixture.open()
        let state = try await reopened.state()
        #expect(LocalCalendarSelection(state: state).selectedKeys == [])
        #expect(state.visible.map { $0.primary.identity.sourceID } == [googleID])
    }

    @Test func partialFailurePreservesTheFailingAccountAndUpdatesTheHealthyOne() async throws {
        let fixture = try LocalFixture(); defer { fixture.cleanup() }
        let store = try await fixture.open(); let generation = await store.beginRefresh()
        try await store.apply(LocalFixture.snapshot(source: "a"), generation: generation)
        try await store.apply(LocalFixture.snapshot(source: "b"), generation: generation)
        let source = ControlledCalendarSource()
        let updated = try LocalFixture.snapshot(source: "a", events: [LocalFixture.event(source: "a", title: "Updated")])
        await source.setResults([.success(updated), .failure(sourceID: "b", category: .calendarReadFailed)])
        let result = try await LocalRefreshService(store: store, source: source).refresh(windows: updated.windows, now: LocalFixture.now)
        #expect(result.snapshots.first(where: { $0.sourceID == "a" })?.events.first?.title == "Updated")
        #expect(result.snapshots.first(where: { $0.sourceID == "b" })?.events.count == 1)
        #expect(result.snapshots.first(where: { $0.sourceID == "b" })?.failureCategory != nil)
    }
    @Test func overlappingRefreshCannotCommitALateResult() async throws {
        let fixture = try LocalFixture(); defer { fixture.cleanup() }
        let store = try await fixture.open(); let source = ControlledCalendarSource()
        let latest = try LocalFixture.snapshot(events: [LocalFixture.event(title: "New selection")])
        await source.setResults([.success(latest)]); await source.suspendFirstRead()
        let service = LocalRefreshService(store: store, source: source)
        let oldTask = Task { try await service.refresh(windows: latest.windows, now: LocalFixture.now) }
        await source.waitForFirstRead()
        _ = try await service.refresh(windows: latest.windows, now: LocalFixture.now)
        await source.releaseFirst(with: [.success(try LocalFixture.snapshot())])
        _ = try await oldTask.value
        #expect(try await store.state().snapshots.first?.events.first?.title == "New selection")
    }
    @Test func deniedPermissionNeverFetchesAndKeepsPriorSnapshotOnDisk() async throws {
        let fixture = try LocalFixture(); defer { fixture.cleanup() }
        let store = try await fixture.open(); let generation = await store.beginRefresh()
        let prior = try LocalFixture.snapshot(); try await store.apply(prior, generation: generation)
        let source = ControlledCalendarSource(); await source.setPermission(.denied)
        await #expect(throws: LocalDataError.calendarPermission) {
            try await LocalRefreshService(store: store, source: source).refresh(windows: prior.windows, now: LocalFixture.now)
        }
        #expect(await source.count() == 0)
        #expect(try await store.state().snapshots.first?.events == prior.events)
    }
    @Test func diagnosticReportExcludesPrivateContentAndIdentifiers() throws {
        var snapshot = try LocalFixture.snapshot(events: [LocalFixture.event(title: "PRIVATE EVENT TITLE")])
        snapshot.events[0].notes = "SECRET_TOKEN_ABC"
        snapshot.calendars[0].name = "private@example.com"
        snapshot.failureCategory = "PRIVATE ERROR WITH A TOKEN"
        let report = RedactedDiagnostics.report(state: LocalState(snapshots: [snapshot]), permission: .fullAccess, version: "test", storageAvailable: true)
        for secret in ["PRIVATE EVENT TITLE", "SECRET_TOKEN_ABC", "private@example.com", "meet.google.com", "PRIVATE ERROR WITH A TOKEN"] {
            #expect(!report.contains(secret))
        }
        #expect(report.contains("event_count"))
        #expect(report.contains("last_local_read"))
    }

    @Test func diagnosticsIdentifyReadableProvidersWithoutDisclosingDisconnectedCaches() async throws {
        let fixture = try LocalFixture()
        defer { fixture.cleanup() }
        let store = try await fixture.open()
        let generation = await store.beginRefresh()
        let appleID = "eventkit/local-id"
        let googleID = GoogleCalendarIdentity.sourceID(connectionID: "private-id", calendarID: "calendar")
        for id in [appleID, googleID] {
            try await store.apply(LocalFixture.snapshot(source: id), generation: generation)
        }
        try await store.recordFailure(sourceID: googleID, category: .calendarReadFailed, generation: generation)
        let cached = try await store.state()
        var account = ProviderConnection(id: "private-id", subject: "subject", email: "private@example.test",
                                         credentialReference: "private-token", scopes: GoogleScopes.required,
                                         calendars: [ProviderCalendar(id: "calendar", name: "Private calendar")],
                                         selectedCalendarIDs: ["calendar"])
        func report(_ permission: CalendarPermission) -> String {
            let visible = GoogleAgenda.visibleState(cached, applePermission: permission.canRead, connections: [account], associations: [])
            return RedactedDiagnostics.report(state: visible, permission: permission, version: "test", storageAvailable: true)
        }
        let both = report(.fullAccess)
        #expect(both.contains("Google Calendar"))
        #expect(both.contains("EventKit"))
        #expect(both.contains("calendarReadFailed"))
        #expect(both.contains("private-id") == false)
        #expect(both.contains("local-id") == false)
        let googleOnly = report(.denied)
        #expect(googleOnly.contains("Google Calendar"))
        #expect(googleOnly.contains("EventKit") == false)
        account.health = .disconnected
        let appleOnly = report(.fullAccess)
        #expect(appleOnly.contains("EventKit"))
        #expect(appleOnly.contains("Google Calendar") == false)
        #expect(appleOnly.contains("calendarReadFailed") == false)
        #expect(try await store.state().snapshots.count == 2)
    }
}
