import Foundation
@testable import MorrowCore

actor GoogleTestCredentials: CredentialStore {
    private var values: [String:Data] = [:]
    func read(_ reference: String) -> Data? { values[reference] }
    func save(_ data: Data, reference: String) { values[reference] = data }
    func remove(_ reference: String) { values[reference] = nil }
}
actor GoogleTestConnectionClient: GoogleConnectionClient {
    private(set) var refreshes = 0
    func refresh(_ tokens: ProviderTokens) -> ProviderTokens { refreshes += 1; return ProviderTokens(accessToken: tokens.accessToken, refreshToken: tokens.refreshToken, expiresAt:.now.addingTimeInterval(3600),scopes:tokens.scopes) }
    func inspect(accessToken: String) -> ProviderProfile {
        ProviderProfile(subject: accessToken.contains("two") ? "subject-two" : "subject-one", email: accessToken.contains("two") ? "two@example.test" : "one@example.test", calendars: [ProviderCalendar(id:"primary",name:"Test calendar",accessRole:"owner",timeZoneID:"UTC",supportsMeet:true)])
    }
    func revoke(token: String) {}
}
func googleRecord(id: String = "event-a", uid: String = "uid-a", title: String = "TEST Google event", operationID: String? = nil) throws -> GoogleEventRecord {
    var object: [String:Any] = ["id":id,"iCalUID":uid,"etag":"\"etag\"","summary":title,"status":"confirmed","start":["dateTime":"2026-11-24T10:00:00Z","timeZone":"UTC"],"end":["dateTime":"2026-11-24T10:30:00Z","timeZone":"UTC"],"hangoutLink":"https://meet.google.com/abc-defg-hij"]
    if let operationID { object["extendedProperties"] = ["private":["morrowOperation":operationID]] }
    return try JSONDecoder().decode(GoogleEventRecord.self,from:JSONSerialization.data(withJSONObject:object))
}
actor GoogleTestAPI: GoogleWorkspaceClient {
    var cursorFailure: ProviderError?
    var readFailure: ProviderError?
    var mutationFailure: ProviderError?
    var changesFound = true
    var eventRecords: [GoogleEventRecord] = []
    var saved: [String:GoogleEventRecord] = [:]
    private(set) var cursorInputs: [String?] = []
    private(set) var reads = 0
    private(set) var inserts: [String] = []
    private(set) var spaces = 0
    private(set) var patches = 0
    func setRecords(_ values:[GoogleEventRecord]) { eventRecords = values }
    func setChanges(_ value:Bool) { changesFound = value }
    func failCursor(_ error:ProviderError?) { cursorFailure = error }
    func failRead(_ error:ProviderError?) { readFailure = error }
    func failMutation(_ error:ProviderError?) { mutationFailure = error }
    func changes(calendarID:String,cursor:String?,token:String) throws -> GoogleChangeCursor {
        cursorInputs.append(cursor)
        if cursor != nil, let cursorFailure { throw cursorFailure }
        return GoogleChangeCursor(next:"cursor-\(cursorInputs.count)",changed:changesFound)
    }
    func events(calendarID:String,windows:[LoadedWindow],timeZone:String,token:String) throws -> [GoogleEventRecord] {
        reads += 1
        if let readFailure { throw readFailure }; return eventRecords
    }
    func createSpace(token:String) throws -> GoogleMeetSpace {
        spaces += 1
        if let mutationFailure { throw mutationFailure }
        return GoogleMeetSpace(name:"spaces/test",link:try MeetingURL("https://meet.google.com/abc-defg-hij"))
    }
    func insert(_ operation:GoogleCreationOperation,token:String) throws -> GoogleEventRecord {
        inserts.append(operation.eventID!)
        let result = try googleRecord(id:operation.eventID!,title:operation.draft!.title,operationID:operation.id)
        saved[operation.eventID!] = result
        if let mutationFailure { throw mutationFailure }; return result
    }
    func event(calendarID:String,eventID:String,token:String) throws -> GoogleEventRecord {
        guard let event = saved[eventID] else { throw ProviderError.notFound }; return event
    }
    func patch(_ operation:GoogleCreationOperation,token:String) throws -> GoogleEventRecord {
        patches += 1
        guard var result = saved[operation.eventID!] else { throw ProviderError.notFound }
        result.summary = operation.draft!.title
        result.start = .init(dateTime:ISO8601DateFormatter().string(from:operation.draft!.start),timeZone:"UTC")
        result.end = .init(dateTime:ISO8601DateFormatter().string(from:operation.draft!.end),timeZone:"UTC")
        saved[operation.eventID!] = result
        if let mutationFailure { throw mutationFailure }; return result
    }
    func removeSaved() { saved = [:] }
}
struct GoogleFixture: Sendable {
    let local: LocalFixture
    let store: LocalStore
    let manager: ProviderConnectionManager
    let api: GoogleTestAPI
    let service: GoogleWorkspaceService
    let connection: ProviderConnection
    let windows: [LoadedWindow]
    static func make(scopes:Set<String> = GoogleScopes.required.union([GoogleScopes.meetCreation,GoogleScopes.ownedEvents])) async throws -> Self {
        let local = try LocalFixture(); let store = try await local.open()
        let manager = ProviderConnectionManager(store:store,credentials:GoogleTestCredentials(),client:GoogleTestConnectionClient())
        let connection = try await manager.connect(tokens:ProviderTokens(accessToken:"private-access-one",refreshToken:"private-refresh-one",expiresAt:.now.addingTimeInterval(3600),scopes:scopes))
        let api = GoogleTestAPI()
        return Self(local:local,store:store,manager:manager,api:api,service:GoogleWorkspaceService(store:store,connections:manager,client:api),connection:connection,windows:LoadedWindow.windows(now:.now,month:CalendarMonth(year:2026,month:11)))
    }
}
