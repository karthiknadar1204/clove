import Foundation
import Testing
@testable import MorrowCore

struct SchedulingGoogleAPITests {
    private func connection() -> ProviderConnection {
        ProviderConnection(id: "connection", subject: "scheduling-subject", email: "host@example.test", credentialReference: "fixture",
                           scopes: GoogleScopes.required.union([GoogleScopes.ownedEvents]), calendars: [], selectedCalendarIDs: [])
    }

    private func body(_ request: URLRequest) throws -> [String: Any] {
        let data = try #require(request.httpBody)
        return try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
    }

    private func query(_ request: URLRequest) throws -> [URLQueryItem] {
        let url = try #require(request.url)
        return try #require(URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems)
    }

    @Test func allDayRepeatUsesExclusiveDatesAndNoConferenceRequest() async throws {
        let first = try LocalDay(year: 2026, month: 3, day: 7)
        let last = try LocalDay(year: 2026, month: 3, day: 9)
        let span = EventSpan.allDay(start: first, exclusiveEnd: last, timeZoneID: "America/New_York")
        var draft = schedulingDraft()
        draft.start = try #require(span.start); draft.end = try #require(span.end); draft.timeZoneID = "America/New_York"
        draft.scheduling?.span = span
        draft.scheduling?.recurrenceRules = ["RRULE:FREQ=WEEKLY;INTERVAL=1;COUNT=4"]
        let operation = GoogleCreationOperation(connection: connection(), kind: .event, draft: draft)
        let reply = String(decoding: try JSONEncoder().encode(schedulingRecord(id: #require(operation.eventID))), as: UTF8.self)
        let transport = SchedulingHTTPSpy([.init(reply, status: 201)])
        _ = try await GoogleWorkspaceAPI(transport: transport).insert(operation, token: "fixture")
        let request = try #require(await transport.requests.first)
        let payload = try body(request)
        #expect(payload["start"] as? [String: String] == ["date": "2026-03-07"])
        #expect(payload["end"] as? [String: String] == ["date": "2026-03-09"])
        #expect(payload["recurrence"] as? [String] == ["RRULE:FREQ=WEEKLY;INTERVAL=1;COUNT=4"])
        #expect(payload["conferenceData"] == nil)
        #expect(payload["attendees"] == nil)
        #expect(payload["location"] as? String == "Design room")
        #expect(payload["description"] as? String == "Review the draft")
        #expect(try query(request).contains(URLQueryItem(name: "sendUpdates", value: "none")))
    }

    @Test func reviewedGuestCreationRequestsUpdatesAndPreservesOperationIdentity() async throws {
        let draft = schedulingDraft(conference: .googleMeet, guests: ["guest@example.test"], reviewed: true)
        let operation = GoogleCreationOperation(connection: connection(), kind: .event, draft: draft)
        let reply = String(decoding: try JSONEncoder().encode(schedulingRecord(id: #require(operation.eventID))), as: UTF8.self)
        let transport = SchedulingHTTPSpy([.init(reply, status: 201)])
        _ = try await GoogleWorkspaceAPI(transport: transport).insert(operation, token: "fixture")
        let request = try #require(await transport.requests.first)
        let payload = try body(request)
        let conference = try #require(payload["conferenceData"] as? [String: Any])
        let creation = try #require(conference["createRequest"] as? [String: Any])
        #expect(creation["requestId"] as? String == operation.id)
        #expect(payload["id"] as? String == operation.eventID)
        #expect(payload["attendees"] as? [[String: String]] == [["email": "guest@example.test"]])
        #expect(try query(request).contains(URLQueryItem(name: "sendUpdates", value: "all")))
        let start = try #require(payload["start"] as? [String: String])
        #expect(start["timeZone"] == "UTC")
        #expect(start["dateTime"] == ISO8601DateFormatter().string(from: draft.start))
    }

    @Test func unreviewedGuestsProduceNoHTTPRequest() async throws {
        let operation = GoogleCreationOperation(connection: connection(), kind: .event,
                                                draft: schedulingDraft(guests: ["guest@example.test"]))
        let transport = SchedulingHTTPSpy([])
        await #expect(throws: ProviderError.invalidEvent) { try await GoogleWorkspaceAPI(transport: transport).insert(operation, token: "fixture") }
        #expect(await transport.requests.isEmpty)
    }

    @Test func instancePatchKeepsInstanceIDAndDoesNotReplaceSeriesRule() async throws {
        var target = try schedulingRecord(id: "series-instance")
        target.recurringEventId = "series-master"; target.originalStartTime = target.start
        let draft = schedulingDraft(guests: ["guest@example.test"], reviewed: true, scope: .occurrence, replaceGuests: true)
        let operation = GoogleCreationOperation(connection: connection(), kind: .edit, draft: draft, editing: target)
        let transport = SchedulingHTTPSpy([.init(String(decoding: try JSONEncoder().encode(target), as: UTF8.self))])
        _ = try await GoogleWorkspaceAPI(transport: transport).patch(operation, token: "fixture")
        let request = try #require(await transport.requests.first)
        let payload = try body(request)
        #expect(request.httpMethod == "PATCH")
        #expect(request.url?.path.hasSuffix("/events/series-instance") == true)
        #expect(request.value(forHTTPHeaderField: "If-Match") == target.etag)
        #expect(payload["recurrence"] == nil)
        #expect(payload["attendees"] as? [[String: String]] == [["email": "guest@example.test"]])
        #expect(payload["conferenceData"] is NSNull)
        #expect(try query(request).contains(URLQueryItem(name: "sendUpdates", value: "all")))
    }

    @Test func conferenceRepairPatchesOnlyConferenceAgainstExistingEvent() async throws {
        let target = try schedulingRecord()
        let operation = GoogleCreationOperation(connection: connection(), kind: .conferenceRepair,
                                                draft: schedulingDraft(conference: .googleMeet), editing: target)
        let transport = SchedulingHTTPSpy([.init(String(decoding: try JSONEncoder().encode(target), as: UTF8.self))])
        _ = try await GoogleWorkspaceAPI(transport: transport).patch(operation, token: "fixture")
        let request = try #require(await transport.requests.first)
        let payload = try body(request)
        #expect(Set(payload.keys) == ["conferenceData"])
        #expect(request.httpMethod == "PATCH")
        #expect(request.url?.path.hasSuffix("/events/" + target.id) == true)
        #expect(request.value(forHTTPHeaderField: "If-Match") == target.etag)
        #expect(try query(request).contains(URLQueryItem(name: "sendUpdates", value: "none")))
    }

    @Test func deleteAcceptsEmpty204AndMaps404WithoutRetry() async throws {
        let target = try schedulingRecord()
        let operation = GoogleCreationOperation(connection: connection(), kind: .delete,
                                                draft: schedulingDraft(reviewed: true), editing: target)
        let success = SchedulingHTTPSpy([.init(status: 204)])
        try await GoogleWorkspaceAPI(transport: success).delete(operation, token: "fixture")
        let request = try #require(await success.requests.first)
        #expect(request.httpMethod == "DELETE")
        #expect(request.value(forHTTPHeaderField: "If-Match") == target.etag)
        #expect(request.httpBody == nil)
        #expect(try query(request).contains(URLQueryItem(name: "sendUpdates", value: "all")))
        let missing = SchedulingHTTPSpy([.init(status: 404)])
        await #expect(throws: ProviderError.notFound) { try await GoogleWorkspaceAPI(transport: missing).delete(operation, token: "fixture") }
        #expect(await missing.requests.count == 1)
    }
}
