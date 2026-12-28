import Foundation
import Testing
@testable import MorrowCore

struct GoogleAgendaTests {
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
