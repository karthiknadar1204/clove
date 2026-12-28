import Foundation
import Testing
@testable import MorrowCore

struct GoogleAgendaTests {
    enum PermissionLoss: CaseIterable { case scope, role, reconnect, missingPermission }

    private func cacheEditableEvent(in store: LocalStore) async throws -> (ProviderConnection, ProviderCalendar, CalendarOccurrence) {
        let source = GoogleCalendarIdentity.sourceID(connectionID: "work", calendarID: "calendar")
        let owner = ProviderCalendar(id: "calendar", name: "Work", accessRole: "owner")
        let account = ProviderConnection(id: "work", subject: source, email: "one@example.test",
                                         credentialReference: "reference", scopes: GoogleScopes.required.union([GoogleScopes.ownedEvents, GoogleScopes.meetCreation]),
                                         calendars: [owner], selectedCalendarIDs: ["calendar"])
        let event = try LocalFixture.event(source: source, canEdit: true)
        let cache = GoogleCalendarCache(connectionID: account.id, calendarID: owner.id, cursor: "cursor",
                                        snapshot: try LocalFixture.snapshot(source: source, events: [event]))
        try await store.commitProviderConnection(account, replacing: nil)
        try await store.commitGoogleCache(cache, expected: nil, connection: account)
        return (account, owner, event)
    }

    @Test(arguments: PermissionLoss.allCases)
    func cachedEditsRequireCurrentPermissionAfterRestart(loss: PermissionLoss) async throws {
        let fixture = try LocalFixture()
        defer { fixture.cleanup() }
        let store = try await fixture.open()
        let (account, owner, event) = try await cacheEditableEvent(in: store)
        let reader = ProviderCalendar(id: owner.id, name: owner.name, accessRole: "reader")
        let profile = ProviderProfile(subject: account.subject, email: account.email, calendars: [loss == .role ? reader : owner])
        let scopes = loss == .scope ? account.scopes.subtracting([GoogleScopes.ownedEvents]) : account.scopes
        var changed = account
        try changed.refresh(profile: profile, grantedScopes: scopes, checkedAt: .now)
        if loss == .reconnect { changed.recordCheckFailure(.revoked) }
        if loss == .missingPermission { changed.recordCheckFailure(.missingPermission) }
        try await store.updateProviderConnection(changed, expected: account)
        let reopened = try await fixture.open()
        let cached = try await reopened.state()
        let accounts = try await reopened.providerConnections()
        #expect(accounts.first?.scopes == scopes)
        let visible = GoogleAgenda.visibleState(cached, applePermission: false, connections: accounts, associations: [])
        let projected = try #require(visible.snapshots.first)
        #expect(projected.calendars.first?.allowsModifications == false)
        #expect(projected.events.first?.canEdit == false)
        #expect(visible.visible.first?.primary.identity == event.identity)
        #expect(cached.snapshots.first?.events.first?.canEdit == true)
        let restored = GoogleAgenda.visibleState(cached, applePermission: false, connections: [account], associations: [])
        #expect(restored.visible.first?.primary.canEdit == true)
        var offline = account
        offline.recordCheckFailure(.offline)
        #expect(offline.health == .temporarilyUnavailable)
        let retained = GoogleAgenda.visibleState(cached, applePermission: false, connections: [offline], associations: [])
        #expect(retained.visible.first?.primary.canEdit == true)
    }

    @Test(arguments: [ProviderError.revoked, .wrongAccount, .missingPermission], [ProviderError.offline, .keychain])
    func failedRetryCannotRestoreCachedEditing(denial: ProviderError, retry: ProviderError) async throws {
        let fixture = try LocalFixture()
        defer { fixture.cleanup() }
        let store = try await fixture.open()
        let (account, owner, _) = try await cacheEditableEvent(in: store)
        var denied = account
        denied.recordCheckFailure(denial)
        try await store.updateProviderConnection(denied, expected: account)
        let persisted = try #require(try await store.providerConnections().first)
        var failed = persisted
        failed.recordCheckFailure(retry)
        try await store.updateProviderConnection(failed, expected: persisted)

        let reopened = try await fixture.open()
        let current = try #require(try await reopened.providerConnections().first)
        #expect(current.health == (denial == .missingPermission ? .missingPermission : .reconnect))
        let cached = try await reopened.state()
        let blocked = GoogleAgenda.visibleState(cached, applePermission: false, connections: [current], associations: [])
        #expect(blocked.visible.first?.primary.canEdit == false)

        var restored = current
        let profile = ProviderProfile(subject: account.subject, email: account.email, calendars: [owner])
        try restored.refresh(profile: profile, grantedScopes: account.scopes, checkedAt: .now)
        try await reopened.updateProviderConnection(restored, expected: current)
        let accounts = try await reopened.providerConnections()
        let visible = GoogleAgenda.visibleState(cached, applePermission: false, connections: accounts, associations: [])
        #expect(visible.visible.first?.primary.canEdit == true)
    }

    @Test func wrongGoogleProfileCannotAddPermissionsOrReplaceCalendarSelections() {
        let owner = ProviderCalendar(id: "calendar", name: "Work", accessRole: "owner")
        let account = ProviderConnection(subject: "work", email: "one@example.test", credentialReference: "work-reference",
                                         scopes: GoogleScopes.required, calendars: [owner], selectedCalendarIDs: [owner.id])
        let other = ProviderProfile(subject: "personal", email: "two@example.test", calendars: [])
        var current = account
        #expect(throws: ProviderError.wrongAccount) {
            try current.refresh(profile: other, grantedScopes: account.scopes.union([GoogleScopes.ownedEvents]), checkedAt: .now)
        }
        #expect(current == account)
    }

    @Test func openEventDetailsFollowChangesToCalendarVisibility() throws {
        let account = "test-account"
        let source = GoogleCalendarIdentity.sourceID(connectionID: account, calendarID: "calendar")
        var connection = ProviderConnection(id: account, subject: source, email: "one@example.test",
                                             credentialReference: "test", scopes: GoogleScopes.required,
                                             calendars: [ProviderCalendar(id: "calendar", name: "Work")],
                                             selectedCalendarIDs: ["calendar"])
        var state = LocalState(snapshots: [try LocalFixture.snapshot(source: source), try LocalFixture.snapshot(source: "eventkit/personal")])
        let google = state.snapshots[0].events[0]
        let apple = state.snapshots[1].events[0]
        func details(for event: CalendarOccurrence, applePermission: Bool) -> CanonicalOccurrence? {
            let readable = GoogleAgenda.visibleState(state, applePermission: applePermission, connections: [connection], associations: [])
            return AgendaProjection(state: readable).occurrence(containing: event.identity)
        }
        #expect(details(for: apple, applePermission: true)?.primary == apple)
        #expect(details(for: apple, applePermission: false) == nil)
        state.snapshots[0].events[0].title = "Updated meeting"
        #expect(details(for: google, applePermission: false)?.primary.title == "Updated meeting")
        connection.selectedCalendarIDs = []
        #expect(details(for: google, applePermission: true) == nil)
        connection.selectedCalendarIDs = ["calendar"]
        connection.health = .disconnected
        #expect(details(for: google, applePermission: true) == nil)
        #expect(details(for: apple, applePermission: true)?.primary == apple)
    }

    @Test func googleAgendaWorksWithoutApplePermissionAndDisconnectedDataIsHidden() throws {
        let connection = ProviderConnection(id:"google-id",subject:"subject",email:"one@example.test",credentialReference:"fixture",scopes:GoogleScopes.required,calendars:[ProviderCalendar(id:"primary",name:"Calendar")],selectedCalendarIDs:["primary"])
        let event = try #require(googleRecord().occurrence(connection:connection,calendar:connection.calendars[0]))
        let source = event.identity.sourceID
        let snapshot = SourceSnapshot(sourceID:source,sourceName:"Google",accountID:connection.subject,calendars:[SourceCalendar(id:"primary",sourceID:source,accountID:connection.subject,name:"Calendar",sourceName:"Google",allowsModifications:false)],events:[event],windows:[],lastSuccess:.now)
        let original = LocalState(snapshots:[try LocalFixture.snapshot(),snapshot])
        let visible = GoogleAgenda.visibleState(original,applePermission:false,connections:[connection],associations:[])
        #expect(visible.snapshots.count == 1 && visible.visible.count == 1)
        var off = connection; off.health = .disconnected
        #expect(GoogleAgenda.visibleState(original,applePermission:false,connections:[off],associations:[]).visible.isEmpty)
    }
    @Test func equalNamesAndTimesNeverMergeWithoutExplicitCalendarAssociation() throws {
        let connection = ProviderConnection(id:"google-id",subject:"subject",email:"one@example.test",credentialReference:"fixture",scopes:GoogleScopes.required,calendars:[ProviderCalendar(id:"primary",name:"Calendar")],selectedCalendarIDs:["primary"])
        let direct = try #require(googleRecord().occurrence(connection:connection,calendar:connection.calendars[0]))
        let identity = OccurrenceIdentity(sourceID:"eventkit/account",accountID:"apple",calendarID:"local",providerEventID:"apple-event",originalStart:direct.identity.originalStart)
        let apple = CalendarOccurrence(identity:identity,title:direct.title,span:direct.span,externalUID:"uid-a")
        let first = SourceSnapshot(sourceID:identity.sourceID,sourceName:"Apple",accountID:"apple",calendars:[SourceCalendar(id:"local",sourceID:identity.sourceID,accountID:"apple",name:"Calendar",sourceName:"Apple",allowsModifications:false)],events:[apple],windows:[],lastSuccess:.now)
        let second = SourceSnapshot(sourceID:direct.identity.sourceID,sourceName:"Google",accountID:"subject",calendars:[SourceCalendar(id:"primary",sourceID:direct.identity.sourceID,accountID:"subject",name:"Calendar",sourceName:"Google",allowsModifications:false)],events:[direct],windows:[],lastSuccess:.now)
        let original = LocalState(snapshots:[first,second])
        #expect(GoogleAgenda.visibleState(original,applePermission:true,connections:[connection],associations:[]).visible.count == 2)
        let association = GoogleCalendarAssociation(localSourceID:identity.sourceID,localCalendarID:"local",connectionID:connection.id,googleCalendarID:"primary")
        let merged = GoogleAgenda.visibleState(original,applePermission:true,connections:[connection],associations:[association]).visible
        #expect(merged.count == 1 && merged[0].records.count == 2)
        #expect(Set(merged[0].records.map(\.identity.sourceID)).count == 2)
    }
    @Test func allDayUsesExclusiveEndAndRecurringIdentityUsesOriginalStart() throws {
        let object:[String:Any] = ["id":"instance","iCalUID":"uid","summary":"TEST all-day","start":["date":"2026-11-24"],"end":["date":"2026-11-26"],"originalStartTime":["date":"2026-11-23"],"recurringEventId":"series"]
        let record = try JSONDecoder().decode(GoogleEventRecord.self,from:JSONSerialization.data(withJSONObject:object))
        let connection = ProviderConnection(subject:"subject",email:"fixture",credentialReference:"fixture",scopes:[],calendars:[],selectedCalendarIDs:[])
        let occurrence = try #require(record.occurrence(connection:connection,calendar:ProviderCalendar(id:"cal",name:"Calendar",timeZoneID:"UTC")))
        #expect(occurrence.span.isAllDay && occurrence.isRecurring)
        #expect(occurrence.identity.originalDay == (try LocalDay(year:2026,month:11,day:23)))
        #expect(!occurrence.span.overlaps(day:try LocalDay(year:2026,month:11,day:26),in:.gmt))
    }
}
