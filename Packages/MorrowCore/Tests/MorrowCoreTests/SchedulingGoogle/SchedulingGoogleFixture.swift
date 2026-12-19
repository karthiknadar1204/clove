import Foundation
import Testing
@testable import MorrowCore

actor SchedulingHTTPSpy: ProviderHTTPTransport {
    struct Reply: Sendable {
        let status: Int
        let body: String
        init(_ body: String = "", status: Int = 200) { self.status = status; self.body = body }
    }
    private var replies: [Reply]
    private(set) var requests: [URLRequest] = []
    init(_ replies: [Reply]) { self.replies = replies }
    func send(_ request: URLRequest) throws -> ProviderHTTPResponse {
        requests.append(request)
        guard !replies.isEmpty else { throw ProviderError.offline }
        let reply = replies.removeFirst()
        return ProviderHTTPResponse(data: Data(reply.body.utf8), statusCode: reply.status, url: request.url)
    }
}

private struct SchedulingConnectionClient: GoogleConnectionClient {
    let role: String
    let supportsMeet: Bool
    func refresh(_ tokens: ProviderTokens) -> ProviderTokens { tokens }
    func inspect(accessToken: String) -> ProviderProfile {
        ProviderProfile(subject: "scheduling-subject", email: "host@example.test", calendars: [
            ProviderCalendar(id: "primary", name: "Scheduling test", accessRole: role, timeZoneID: "UTC", supportsMeet: supportsMeet)
        ])
    }
    func revoke(token: String) {}
}

actor SchedulingGoogleClient: GoogleWorkspaceClient {
    struct Read: Equatable, Sendable { let calendarID: String; let windows: [LoadedWindow] }
    private var saved: [String: GoogleEventRecord] = [:]
    private var records: [GoogleEventRecord] = []
    private var readFailure: ProviderError?
    private var insertFailure: ProviderError?
    private var applyFailedInsert = false
    private var deleteFailure: ProviderError?
    private var applyFailedDelete = false
    private var patchFailure: ProviderError?
    private var failedPatchResult: GoogleEventRecord?
    private(set) var inserts: [GoogleCreationOperation] = []
    private(set) var patches: [GoogleCreationOperation] = []
    private(set) var deletes: [GoogleCreationOperation] = []
    private(set) var reads: [Read] = []
    private(set) var spaces = 0
    func put(_ event: GoogleEventRecord) { saved[event.id] = event }
    func setRecords(_ values: [GoogleEventRecord]) { records = values }
    func failReads(_ error: ProviderError?) { readFailure = error }
    func failInsert(_ error: ProviderError?, apply: Bool = false) { insertFailure = error; applyFailedInsert = apply }
    func failDelete(_ error: ProviderError?, apply: Bool = false) { deleteFailure = error; applyFailedDelete = apply }
    func failPatch(_ error: ProviderError?, applying result: GoogleEventRecord? = nil) { patchFailure = error; failedPatchResult = result }
    func changes(calendarID: String, cursor: String?, token: String) -> GoogleChangeCursor { GoogleChangeCursor(next: "next", changed: true) }
    func events(calendarID: String, windows: [LoadedWindow], timeZone: String, token: String) throws -> [GoogleEventRecord] {
        reads.append(Read(calendarID: calendarID, windows: windows))
        if let readFailure { throw readFailure }
        return records
    }
    func createSpace(token: String) throws -> GoogleMeetSpace {
        spaces += 1
        return GoogleMeetSpace(name: "spaces/test", link: try MeetingURL("https://meet.google.com/abc-defg-hij"))
    }
    func insert(_ operation: GoogleCreationOperation, token: String) throws -> GoogleEventRecord {
        inserts.append(operation)
        let result = try schedulingRecord(id: #require(operation.eventID), title: #require(operation.draft).title, operationID: operation.id)
        if insertFailure == nil || applyFailedInsert { saved[result.id] = result }
        if let insertFailure { throw insertFailure }
        return result
    }
    func event(calendarID: String, eventID: String, token: String) throws -> GoogleEventRecord {
        guard let value = saved[eventID] else { throw ProviderError.notFound }
        return value
    }
    func patch(_ operation: GoogleCreationOperation, token: String) throws -> GoogleEventRecord {
        patches.append(operation)
        let id = try #require(operation.eventID)
        guard var value = saved[id] else { throw ProviderError.notFound }
        if let patchFailure {
            if let failedPatchResult { saved[id] = failedPatchResult }
            throw patchFailure
        }
        if operation.kind == .conferenceRepair { value.hangoutLink = "https://meet.google.com/abc-defg-hij" }
        else { value.summary = operation.draft?.title }
        saved[id] = value
        return value
    }
    func delete(_ operation: GoogleCreationOperation, token: String) throws {
        deletes.append(operation)
        let id = try #require(operation.eventID)
        if deleteFailure == nil || applyFailedDelete { saved[id] = nil }
        if let deleteFailure { throw deleteFailure }
    }
}

func schedulingRecord(id: String = "scheduled-event", title: String = "Scheduled review", operationID: String? = nil) throws -> GoogleEventRecord {
    var record = try googleRecord(id: id, title: title, operationID: operationID)
    record.organizer = .init(email: "host@example.test", isSelf: true)
    return record
}

func schedulingDraft(connectionID: String = "connection", conference: SchedulingConference = .none,
                     guests: [String] = [], reviewed: Bool = false, scope: SchedulingEditScope = .occurrence,
                     recurrenceRules: [String] = [], replaceGuests: Bool = false) -> GoogleEventDraft {
    let start = Date(timeIntervalSince1970: 1_795_514_400)
    let end = start.addingTimeInterval(1800)
    let span = EventSpan.timed(start: start, end: end, timeZoneID: "UTC")
    return GoogleEventDraft(connectionID: connectionID, calendarID: "primary", title: "Scheduled review", start: start, end: end,
                            timeZoneID: "UTC", guests: guests, invitationsConfirmed: reviewed,
                            scheduling: GoogleScheduleFields(span: span, location: "Design room", notes: "Review the draft", conference: conference,
                                                             recurrenceRules: recurrenceRules, scope: scope, replaceGuests: replaceGuests))
}

struct SchedulingGoogleFixture {
    let local: LocalFixture
    let store: LocalStore
    let connection: ProviderConnection
    let client: SchedulingGoogleClient
    let service: GoogleWorkspaceService
    static func make(role: String = "owner", supportsMeet: Bool = true,
                     scopes: Set<String> = GoogleScopes.required.union([GoogleScopes.ownedEvents])) async throws -> Self {
        let local = try LocalFixture()
        let store = try await local.open()
        let manager = ProviderConnectionManager(store: store, credentials: GoogleTestCredentials(), client: SchedulingConnectionClient(role: role, supportsMeet: supportsMeet))
        let connection = try await manager.connect(tokens: ProviderTokens(accessToken: "scheduling-fixture-access", refreshToken: "scheduling-fixture-refresh",
                                                                          expiresAt: .now.addingTimeInterval(3600), scopes: scopes))
        let client = SchedulingGoogleClient()
        return Self(local: local, store: store, connection: connection, client: client,
                    service: GoogleWorkspaceService(store: store, connections: manager, client: client))
    }
}
