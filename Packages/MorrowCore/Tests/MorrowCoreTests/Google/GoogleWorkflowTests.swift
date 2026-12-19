import Foundation
import Testing
@testable import MorrowCore

struct GoogleWorkflowTests {
    @Test func olderCachedEventsReloadNewWriteMetadataWithoutAProviderChange() async throws {
        let f = try await GoogleFixture.make(); defer { f.local.cleanup() }
        var event = try googleRecord()
        await f.api.setRecords([event]); try await f.service.sync(connectionID: f.connection.id, windows: f.windows)
        let cached = try #require(try await f.store.googleCache(connectionID: f.connection.id, calendarID: "primary"))
        var json = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(cached)) as? [String: Any])
        json["recordVersion"] = nil
        let older = try JSONDecoder().decode(GoogleCalendarCache.self, from: JSONSerialization.data(withJSONObject: json))
        let connection = try #require(try await f.store.providerConnections().first)
        try await f.store.commitGoogleCache(older, expected: cached, connection: connection)
        event.organizer = .init(email: "owner@example.test", isSelf: true)
        await f.api.setRecords([event]); await f.api.setChanges(false)
        try await f.service.sync(connectionID: f.connection.id, windows: f.windows)
        #expect(await f.api.reads == 2)
        #expect(try await f.store.googleCache(connectionID: f.connection.id, calendarID: "primary")?.snapshot.events.first?.canEdit == true)
    }
    @Test func fullAndIncrementalSyncPublishOnlyCompleteSnapshots() async throws {
        let f = try await GoogleFixture.make(); defer { f.local.cleanup() }
        await f.api.setRecords([try googleRecord()])
        try await f.service.sync(connectionID:f.connection.id,windows:f.windows)
        let first = try #require(await f.store.googleCache(connectionID:f.connection.id,calendarID:"primary"))
        #expect(first.snapshot.events.count == 1)
        await f.api.setChanges(false)
        try await f.service.sync(connectionID:f.connection.id,windows:f.windows)
        #expect(await f.api.reads == 1)
        #expect(try await f.store.googleCache(connectionID:f.connection.id,calendarID:"primary")?.cursor != first.cursor)
        await f.api.setChanges(true); await f.api.failRead(.offline)
        await #expect(throws:ProviderError.offline) { try await f.service.sync(connectionID:f.connection.id,windows:f.windows) }
        #expect(try await f.store.state().snapshots.first?.events.count == 1)
        #expect(try await f.store.state().failures.count == 1)
    }
    @Test func invalidCursorForcesAnEmptyReplacementInsteadOfResurrectingDeletedEvents() async throws {
        let f = try await GoogleFixture.make(); defer { f.local.cleanup() }
        await f.api.setRecords([try googleRecord()]); try await f.service.sync(connectionID:f.connection.id,windows:f.windows)
        await f.api.failCursor(.cursorExpired); await f.api.setChanges(false); await f.api.setRecords([])
        try await f.service.sync(connectionID:f.connection.id,windows:f.windows)
        #expect(try await f.store.state().snapshots.first?.events.isEmpty == true)
        #expect(await f.api.cursorInputs.last! == nil)
        #expect(await f.api.reads == 2)
    }
    @Test func cancellationAndRecurringChangesAreReadFromExpandedGoogleWindows() async throws {
        let f = try await GoogleFixture.make(); defer { f.local.cleanup() }
        var first = try googleRecord(); first.recurringEventId = "series"; first.originalStartTime = first.start
        var canceled = try googleRecord(id:"canceled"); canceled.status = "cancelled"; canceled.start = nil; canceled.end = nil
        await f.api.setRecords([first,canceled]); try await f.service.sync(connectionID:f.connection.id,windows:f.windows)
        let state = try await f.store.state()
        #expect(state.snapshots.first?.events.count == 1)
        #expect(state.snapshots.first?.events.first?.isRecurring == true)
    }
    @Test func lateCacheCannotReviveDisconnectedOrDeselectedConnections() async throws {
        let f = try await GoogleFixture.make(); defer { f.local.cleanup() }
        let current = try await f.manager.access(f.connection.id,requiring:[GoogleScopes.events]).connection
        let source = GoogleCalendarIdentity.sourceID(connectionID:current.id,calendarID:"primary")
        let snapshot = SourceSnapshot(sourceID:source,sourceName:"Google",accountID:current.subject,calendars:[SourceCalendar(id:"primary",sourceID:source,accountID:current.subject,name:"Calendar",sourceName:"Google",allowsModifications:false)],events:[],windows:f.windows,lastSuccess:.now)
        let cache = GoogleCalendarCache(connectionID:current.id,calendarID:"primary",cursor:"cursor",snapshot:snapshot)
        try await f.manager.selectCalendar(connectionID:current.id,calendarID:"primary",selected:false)
        await #expect(throws:ProviderError.stale) { try await f.store.commitGoogleCache(cache,expected:nil,connection:current) }
        try await f.manager.disconnect(current.id,revokeAtGoogle:false)
        await #expect(throws:ProviderError.stale) { try await f.store.commitGoogleCache(cache,expected:nil,connection:current) }
    }
    @Test func instantMeetDoesNotCreateCalendarEventsAndTimeoutSurvivesRestart() async throws {
        let f = try await GoogleFixture.make(); defer { f.local.cleanup() }
        await f.api.failMutation(.offline)
        let unknown = try await f.service.createMeet(connectionID:f.connection.id)
        #expect(unknown.state == .unknown)
        let reopened = try await f.local.open()
        let restarted = GoogleWorkspaceService(store:reopened,connections:f.manager,client:f.api)
        await #expect(throws:ProviderError.unknownOutcome) { try await restarted.createMeet(connectionID:f.connection.id) }
        #expect(await f.api.spaces == 1)
        #expect(await f.api.inserts.isEmpty)
        try await restarted.acknowledgeSeparateAction(operationID:unknown.id)
        await f.api.failMutation(nil)
        #expect(try await restarted.createMeet(connectionID:f.connection.id).state == .succeeded)
    }
    @Test func calendarTimeoutReconcilesSameEventWithoutSendingAnotherInsert() async throws {
        let f = try await GoogleFixture.make(); defer { f.local.cleanup() }
        await f.api.failMutation(.offline)
        let draft = GoogleEventDraft(connectionID:f.connection.id,calendarID:"primary",title:"TEST Meeting")
        let unknown = try await f.service.createEvent(draft:draft)
        #expect(unknown.state == .unknown)
        let reopened = try await f.local.open()
        let restarted = GoogleWorkspaceService(store:reopened,connections:f.manager,client:f.api)
        let recovered = try await restarted.reconcile(operationID:unknown.id)
        #expect(recovered.id == unknown.id && recovered.state == .succeeded)
        #expect(recovered.invitationRequestAccepted == nil)
        #expect(await f.api.inserts.count == 1)
    }
    @Test func explicitRetryKeepsOriginalEventAndConferenceRequestIdentity() async throws {
        let f = try await GoogleFixture.make(); defer { f.local.cleanup() }
        await f.api.failMutation(.offline)
        let unknown = try await f.service.createEvent(draft:GoogleEventDraft(connectionID:f.connection.id,calendarID:"primary",title:"TEST Meeting"))
        await f.api.removeSaved(); await f.api.failMutation(nil)
        let retried = try await f.service.retryEvent(operationID:unknown.id)
        #expect(retried.eventID == unknown.eventID)
        #expect(await f.api.inserts == [unknown.eventID!,unknown.eventID!])
    }
    @Test func missingOptionalScopePreservesReadConnectionAndSendsNoWrite() async throws {
        let f = try await GoogleFixture.make(scopes:GoogleScopes.required); defer { f.local.cleanup() }
        await #expect(throws:ProviderError.missingPermission) { try await f.service.createMeet(connectionID:f.connection.id) }
        await #expect(throws:ProviderError.missingPermission) { try await f.service.createEvent(draft:GoogleEventDraft(connectionID:f.connection.id,calendarID:"primary",title:"TEST")) }
        #expect(await f.api.spaces == 0)
        #expect(try await f.manager.connections().first?.isActive == true)
        #expect(try await f.manager.connections().first?.scopes == GoogleScopes.required)
    }
    @Test func ownedEventEditUsesTheSavedIdentityAndCanRecoverALostReply() async throws {
        let f = try await GoogleFixture.make(); defer { f.local.cleanup() }
        let original = try await f.service.createEvent(draft:GoogleEventDraft(connectionID:f.connection.id,calendarID:"primary",title:"TEST Original"))
        var draft = original.draft!; draft.title = "TEST Changed"
        await f.api.failMutation(.offline)
        let pending = try await f.service.createEvent(draft:draft,editing:original)
        #expect(pending.kind == .edit && pending.eventID == original.eventID && pending.state == .unknown)
        let recovered = try await f.service.reconcile(operationID:pending.id)
        #expect(recovered.state == .succeeded && recovered.event?.summary == "TEST Changed")
        #expect(try await f.store.googleDraft()?.editingOperationID == recovered.id)
        #expect(await f.api.inserts.count == 1)
        #expect(await f.api.patches == 1)
    }
    @Test func successfulDraftResumesAsAnEditAndCannotAccidentallyInsertAgain() async throws {
        let f = try await GoogleFixture.make(); defer { f.local.cleanup() }
        let created = try await f.service.createEvent(draft:GoogleEventDraft(connectionID:f.connection.id,calendarID:"primary",title:"TEST Kept identity"))
        let resumed = try #require(try await f.store.googleDraft())
        #expect(resumed.editingOperationID == created.id)
        let reopened = try await f.local.open()
        #expect(try await reopened.googleDraft() == resumed)
        let restarted = GoogleWorkspaceService(store:reopened,connections:f.manager,client:f.api)
        await #expect(throws:ProviderError.stale) { try await restarted.createEvent(draft:resumed) }
        #expect(await f.api.inserts.count == 1)
    }
    @Test(arguments: [false, true])
    func reconciliationPreservesUnsentDraft(editingSameEvent: Bool) async throws {
        let f = try await GoogleFixture.make(); defer { f.local.cleanup() }
        let created = try await f.service.createEvent(draft: GoogleEventDraft(connectionID: f.connection.id, calendarID: "primary", title: "TEST Saved event"))
        var retained = try #require(try await f.store.googleDraft())
        retained.title = "Unsent work that must survive a status check"
        if !editingSameEvent { retained.editingOperationID = nil }
        try await f.store.saveGoogleDraft(retained)
        let refreshed = try await f.service.reconcile(operationID: created.id)
        #expect(refreshed.state == .succeeded)
        #expect(try await f.store.googleDraft() == retained)
        #expect(await f.api.inserts.count == 1)
    }
    @Test func minimalEditRejectsRecurrenceAndGuestChanges() async throws {
        let f = try await GoogleFixture.make(); defer { f.local.cleanup() }
        var original = try await f.service.createEvent(draft:GoogleEventDraft(connectionID:f.connection.id,calendarID:"primary",title:"TEST Original"))
        var draft = original.draft!
        draft.guests = ["guest@example.test"]; draft.invitationsConfirmed = true
        await #expect(throws:ProviderError.unsupported) { try await f.service.createEvent(draft:draft,editing:original) }
        draft.guests = []; original.event?.recurrence = ["RRULE:FREQ=DAILY"]
        await #expect(throws:ProviderError.unsupported) { try await f.service.createEvent(draft:draft,editing:original) }
        #expect(await f.api.patches == 0)
    }
    @Test func invalidDraftAndUnreviewedGuestsNeverReachGoogle() async throws {
        let f = try await GoogleFixture.make(); defer { f.local.cleanup() }
        let draft = GoogleEventDraft(connectionID:f.connection.id,calendarID:"primary",title:"TEST",guests:["guest@example.test"],invitationsConfirmed:false)
        await #expect(throws:ProviderError.invalidEvent) { try await f.service.createEvent(draft:draft) }
        #expect(await f.api.inserts.isEmpty)
        #expect(try await f.store.googleOperations().isEmpty)
    }
}

struct GoogleStorageTests {
    @Test func versionFiveMigrationKeepsDraftsAndRoomsAndNeverStoresOAuthTokens() async throws {
        let fixture = try LocalFixture(); defer { fixture.cleanup() }
        do {
            let store = try await fixture.open()
            try await store.saveRoom(SavedRoom(name:"Kept",link:MeetingURL("https://meet.google.com/abc-defg-hij")))
            var draft = MeetingDraft(); draft.title="Kept draft"; try await store.saveMeetingDraft(draft)
        }
        try fixture.legacySQL("DROP TABLE google_calendar_cache; DROP TABLE google_operations; DROP TABLE google_associations; PRAGMA user_version=5;")
        let reopened = try await fixture.open()
        #expect(try await reopened.state().rooms.count == 1)
        #expect(try await reopened.meetingDraft()?.title == "Kept draft")
        #expect(try await reopened.googleOperations().isEmpty)
        #expect(try FileManager.default.contentsOfDirectory(atPath:fixture.directory.path).contains { $0.hasPrefix("pre-migration-v5-") })
        let manager = ProviderConnectionManager(store:reopened,credentials:GoogleTestCredentials(),client:GoogleTestConnectionClient())
        _ = try await manager.connect(tokens:ProviderTokens(accessToken:"private-access-one",refreshToken:"private-refresh-one",expiresAt:.now.addingTimeInterval(3600),scopes:GoogleScopes.required))
        for file in try FileManager.default.contentsOfDirectory(at:fixture.directory,includingPropertiesForKeys:nil) where !file.hasDirectoryPath {
            let data = try Data(contentsOf:file)
            #expect(data.range(of:Data("private-access-one".utf8)) == nil)
            #expect(data.range(of:Data("private-refresh-one".utf8)) == nil)
        }
    }
    @Test func malformedAndCanceledDatesRemainDistinct() throws {
        #expect(try GoogleEventDraft(connectionID:"a",calendarID:"b",title:"Valid",start:Date(timeIntervalSince1970:100.99),end:Date(timeIntervalSince1970:200.99)).validated().start == Date(timeIntervalSince1970:100))
        #expect(throws:ProviderError.invalidEvent) { try GoogleEventDraft(connectionID:"a",calendarID:"b",title:"Valid",timeZoneID:"not-a-zone").validated() }
        #expect(throws:ProviderError.invalidEvent) { try GoogleEventDraft(connectionID:"a",calendarID:"b",title:"Valid",guests:["not-an-email"],invitationsConfirmed:true).validated() }
    }
}
