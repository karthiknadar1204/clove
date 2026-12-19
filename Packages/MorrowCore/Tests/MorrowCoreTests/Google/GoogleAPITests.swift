import Foundation
import Testing
@testable import MorrowCore

private actor GoogleHTTPSpy: ProviderHTTPTransport {
    struct Reply: Sendable { let status:Int; let body:String; init(_ body:String,status:Int=200){self.body=body;self.status=status} }
    var replies:[Reply]
    private(set) var requests:[URLRequest] = []
    init(_ replies:[Reply]) { self.replies=replies }
    func send(_ request:URLRequest) throws -> ProviderHTTPResponse {
        requests.append(request)
        guard !replies.isEmpty else { throw ProviderError.offline }
        let reply = replies.removeFirst()
        return ProviderHTTPResponse(data:Data(reply.body.utf8),statusCode:reply.status,url:request.url)
    }
}
struct GoogleAPITests {
    @Test func changeCursorPaginatesWithoutIllegalTimeFilters() async throws {
        let spy = GoogleHTTPSpy([.init(#"{"items":[{"id":"a"}],"nextPageToken":"page-two"}"#),.init(#"{"items":[{"id":"b"}],"nextSyncToken":"next-cursor"}"#)])
        let api = GoogleWorkspaceAPI(transport:spy)
        let result = try await api.changes(calendarID:"person@example.test",cursor:"old-cursor",token:"fictional-token")
        #expect(result.next == "next-cursor" && result.changed)
        let requests = await spy.requests
        #expect(requests.count == 2)
        for request in requests {
            let query = URLComponents(url:request.url!,resolvingAgainstBaseURL:false)!.queryItems!
            #expect(!query.contains { ["timeMin","timeMax","orderBy"].contains($0.name) })
            #expect(query.contains(URLQueryItem(name:"syncToken",value:"old-cursor")))
            #expect(query.contains(URLQueryItem(name:"singleEvents",value:"false")))
            #expect(request.value(forHTTPHeaderField:"Authorization") == "Bearer fictional-token")
        }
        #expect(URLComponents(url:requests[1].url!,resolvingAgainstBaseURL:false)!.queryItems!.contains(URLQueryItem(name:"pageToken",value:"page-two")))
    }
    @Test func boundedExpandedReadPaginatesAndNeverSendsASyncCursor() async throws {
        let event = String(decoding:try JSONEncoder().encode(googleRecord()),as:UTF8.self)
        let spy = GoogleHTTPSpy([.init("{\"items\":[\(event)],\"nextPageToken\":\"two\"}"),.init("{\"items\":[\(event)]}"),.init("{\"items\":[\(event)]}")])
        let result = try await GoogleWorkspaceAPI(transport:spy).events(calendarID:"test/segment@calendar",windows:LoadedWindow.windows(now:.now,month:CalendarMonth(year:2026,month:11)),timeZone:"UTC",token:"fictional")
        #expect(result.count == 1)
        for request in await spy.requests {
            let parts = URLComponents(url:request.url!,resolvingAgainstBaseURL:false)!
            #expect(parts.percentEncodedPath.contains("test%2Fsegment%40calendar"))
            #expect(!parts.queryItems!.contains { $0.name == "syncToken" })
            #expect(parts.queryItems!.contains(URLQueryItem(name:"singleEvents",value:"true")))
        }
    }
    @Test func repeatedPageAndMissingFinalCursorFailInsteadOfPublishingPartialData() async throws {
        let spy = GoogleHTTPSpy([.init(#"{"items":[],"nextPageToken":"same"}"#),.init(#"{"items":[],"nextPageToken":"same"}"#)])
        await #expect(throws:ProviderError.invalidResponse) { try await GoogleWorkspaceAPI(transport:spy).changes(calendarID:"primary",cursor:nil,token:"fixture") }
        let noCursor = GoogleHTTPSpy([.init(#"{"items":[]}"#)])
        await #expect(throws:ProviderError.invalidResponse) { try await GoogleWorkspaceAPI(transport:noCursor).changes(calendarID:"primary",cursor:nil,token:"fixture") }
    }
    @Test func instantCreationUsesOnlyMeetEndpointAndAcceptsOnlyMeetURLs() async throws {
        let spy = GoogleHTTPSpy([.init(#"{"name":"spaces/test","meetingUri":"https://meet.google.com/abc-defg-hij"}"#)])
        let result = try await GoogleWorkspaceAPI(transport:spy).createSpace(token:"fixture")
        #expect(result.link.isGoogleMeet)
        let request = try #require(await spy.requests.first)
        #expect(request.httpMethod == "POST" && request.url?.absoluteString == "https://meet.googleapis.com/v2/spaces")
        #expect(String(decoding:request.httpBody!,as:UTF8.self) == "{}")
        let unsafe = GoogleHTTPSpy([.init(#"{"name":"spaces/test","meetingUri":"https://meet.google.com.evil.example/abc-defg-hij"}"#)])
        await #expect(throws:ProviderError.invalidResponse) { try await GoogleWorkspaceAPI(transport:unsafe).createSpace(token:"fixture") }
    }
    @Test func insertSeparatesEventIDConferenceIdentityAndInvitationRequest() async throws {
        let connection = ProviderConnection(subject:"subject",email:"host@example.test",credentialReference:"fixture",scopes:GoogleScopes.required,calendars:[],selectedCalendarIDs:[])
        let draft = GoogleEventDraft(connectionID:connection.id,calendarID:"primary",title:"TEST",guests:["guest@example.test"],invitationsConfirmed:true)
        let operation = GoogleCreationOperation(connection:connection,kind:.event,draft:draft)
        let event = String(decoding:try JSONEncoder().encode(googleRecord(id:operation.eventID!,operationID:operation.id)),as:UTF8.self)
        let spy = GoogleHTTPSpy([.init(event,status:201)])
        _ = try await GoogleWorkspaceAPI(transport:spy).insert(operation,token:"fixture")
        let request = try #require(await spy.requests.first)
        let body = try JSONSerialization.jsonObject(with:request.httpBody!) as! [String:Any]
        #expect(body["id"] as? String == operation.eventID)
        let conference = body["conferenceData"] as! [String:Any]
        #expect((conference["createRequest"] as! [String:Any])["requestId"] as? String == operation.id)
        #expect(URLComponents(url:request.url!,resolvingAgainstBaseURL:false)!.queryItems!.contains(URLQueryItem(name:"sendUpdates",value:"all")))
        #expect(URLComponents(url:request.url!,resolvingAgainstBaseURL:false)!.queryItems!.contains(URLQueryItem(name:"conferenceDataVersion",value:"1")))
    }
    @Test func editsUseIfMatchAndNeverPostAnotherEvent() async throws {
        let connection = ProviderConnection(subject:"subject",email:"host@example.test",credentialReference:"fixture",scopes:GoogleScopes.required,calendars:[],selectedCalendarIDs:[])
        let original = try googleRecord()
        let draft = GoogleEventDraft(connectionID:connection.id,calendarID:"primary",title:"Changed")
        let operation = GoogleCreationOperation(connection:connection,kind:.edit,draft:draft,editing:original)
        let spy = GoogleHTTPSpy([.init(String(decoding:try JSONEncoder().encode(original),as:UTF8.self))])
        _ = try await GoogleWorkspaceAPI(transport:spy).patch(operation,token:"fixture")
        let request = try #require(await spy.requests.first)
        #expect(request.httpMethod == "PATCH")
        #expect(request.value(forHTTPHeaderField:"If-Match") == original.etag)
        #expect(URLComponents(url:request.url!,resolvingAgainstBaseURL:false)!.queryItems!.contains(URLQueryItem(name:"sendUpdates",value:"none")))
        #expect(!(String(decoding:request.httpBody!,as:UTF8.self).contains("conferenceData")))
    }
    @Test(arguments:[(401,ProviderError.revoked),(403,.missingPermission),(404,.notFound),(409,.conflict),(410,.notFound),(412,.changedEvent),(429,.quota),(500,.offline)])
    func statusCodesKeepPermissionConflictAndNetworkDistinct(_ pair:(Int,ProviderError)) async throws {
        let spy = GoogleHTTPSpy([.init("{}",status:pair.0)])
        await #expect(throws:pair.1) { try await GoogleWorkspaceAPI(transport:spy).event(calendarID:"primary",eventID:"event",token:"fixture") }
    }
}
