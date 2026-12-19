#if DEBUG
import Foundation
import MorrowCore

/// Synthetic provider data for explicitly labelled integration runs.
actor DevelopmentGoogleWorkspaceClient: GoogleWorkspaceClient {
    private struct Stored: Codable { var records: [String: GoogleEventRecord]; var version: Int }
    private var records: [String: GoogleEventRecord] = [:]
    private var inserts = 0
    private var spaces = 0
    private var version = 1
    private let file: URL?
    init(directory: URL? = nil) {
        file = directory?.appendingPathComponent("controlled-google-events.json")
        if let file, let data = try? Data(contentsOf: file), let state = try? JSONDecoder().decode(Stored.self, from: data) { records = state.records; version = state.version }
    }
    private func key(_ token: String, _ event: String) -> String { (token.hasSuffix("2") || token.contains("-two-") ? "two/" : "one/") + event }
    private func persist() throws {
        guard let file else { return }
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(Stored(records: records, version: version)).write(to: file, options: .atomic)
    }
    private func allowed() throws { if ProcessInfo.processInfo.arguments.contains("--google-write-denied") { throw ProviderError.missingPermission } }
    func changes(calendarID: String, cursor: String?, token: String) throws -> GoogleChangeCursor {
        if ProcessInfo.processInfo.arguments.contains("--google-sync-fails") { throw ProviderError.offline }
        return GoogleChangeCursor(next: "fixture-cursor-\(version)", changed: cursor != "fixture-cursor-\(version)")
    }
    func events(calendarID: String, windows: [LoadedWindow], timeZone: String, token: String) throws -> [GoogleEventRecord] {
        var result = records.filter { $0.key.hasPrefix(key(token, "")) && $0.value.status != "cancelled" }.map(\.value)
        let start = Date().addingTimeInterval(600), end = start.addingTimeInterval(1800)
        result.append(try decode(["id":"fixture-agenda", "iCalUID":"fixture-uid", "etag":"\"fixture-agenda\"", "organizer":["self":true], "summary": token.hasSuffix("2") ? "TEST Google second account" : "TEST Google standup", "status":"confirmed", "start":["dateTime":ISO8601DateFormatter().string(from:start),"timeZone":timeZone], "end":["dateTime":ISO8601DateFormatter().string(from:end),"timeZone":timeZone], "hangoutLink":"https://meet.google.com/abc-defg-hij"]))
        return result
    }
    func createSpace(token: String) throws -> GoogleMeetSpace {
        spaces += 1; try allowed()
        if ProcessInfo.processInfo.arguments.contains("--google-meet-timeout") { throw ProviderError.offline }
        return GoogleMeetSpace(name: "spaces/fixture-\(spaces)", link: try MeetingURL("https://meet.google.com/abc-defg-hij"))
    }
    func insert(_ operation: GoogleCreationOperation, token: String) throws -> GoogleEventRecord {
        try allowed(); inserts += 1
        guard let draft = operation.draft, let id = operation.eventID else { throw ProviderError.invalidEvent }
        if let existing = records[key(token,id)] { return existing }
        if inserts == 1, ProcessInfo.processInfo.arguments.contains("--google-event-timeout"), ProcessInfo.processInfo.arguments.contains("--google-drop-timedout-event") { throw ProviderError.offline }
        var body = fields(draft)
        body.merge(["id":id,"etag":"\"fixture-\(version)\"","iCalUID":id+"@fixture","status":"confirmed","organizer":["self":true],"extendedProperties":["private":["morrowOperation":operation.id]]]) { _, new in new }
        body["attendees"] = draft.guests.map { ["email":$0] }
        if (draft.scheduling?.conference ?? .googleMeet) == .googleMeet {
            if ProcessInfo.processInfo.arguments.contains("--google-conference-failure") { body["conferenceData"] = ["createRequest":["status":["statusCode":"failure"]]] }
            else if ProcessInfo.processInfo.arguments.contains("--google-conference-pending") { body["conferenceData"] = ["createRequest":["status":["statusCode":"pending"]]] }
            else { body["hangoutLink"] = "https://meet.google.com/abc-defg-hij" }
        }
        let event = try decode(body); records[key(token,id)] = event; version += 1; try persist()
        if inserts == 1, ProcessInfo.processInfo.arguments.contains("--google-event-timeout") { throw ProviderError.offline }
        return event
    }
    func event(calendarID: String, eventID: String, token: String) throws -> GoogleEventRecord {
        guard var result = records[key(token,eventID)], result.status != "cancelled" else { throw ProviderError.notFound }
        if ProcessInfo.processInfo.arguments.contains("--google-conference-pending"), result.conferenceState == "pending" {
            result.hangoutLink = "https://meet.google.com/abc-defg-hij"; records[key(token,eventID)] = result; try persist()
        }
        return result
    }
    func patch(_ operation: GoogleCreationOperation, token: String) throws -> GoogleEventRecord {
        try allowed()
        guard let draft = operation.draft, let id = operation.eventID, let event = records[key(token,id)] else { throw ProviderError.notFound }
        guard event.etag == operation.event?.etag else { throw ProviderError.changedEvent }
        var body = (try JSONSerialization.jsonObject(with: JSONEncoder().encode(event))) as? [String: Any] ?? [:]
        if operation.kind == .conferenceRepair { body["hangoutLink"] = "https://meet.google.com/abc-defg-hij"; body["conferenceData"] = nil }
        else {
            body.merge(fields(draft)) { _, new in new }
            if draft.scheduling?.replaceGuests == true { body["attendees"] = draft.guests.map { ["email":$0] } }
            if let rich = draft.scheduling, rich.conference != .googleMeet { body["hangoutLink"] = nil; body["conferenceData"] = nil }
        }
        version += 1; body["etag"] = "\"fixture-\(version)\""
        let updated = try decode(body); records[key(token,id)] = updated; try persist(); return updated
    }
    func delete(_ operation: GoogleCreationOperation, token: String) throws {
        try allowed()
        guard let id = operation.eventID, let event = records[key(token,id)] else { throw ProviderError.notFound }
        guard event.etag == operation.event?.etag else { throw ProviderError.changedEvent }
        records.removeValue(forKey:key(token,id)); version += 1; try persist()
        if ProcessInfo.processInfo.arguments.contains("--google-delete-timeout") { throw ProviderError.offline }
    }
    private func fields(_ draft: GoogleEventDraft) -> [String: Any] {
        var body: [String:Any] = ["summary":draft.title,"start":["dateTime":ISO8601DateFormatter().string(from:draft.start),"timeZone":draft.timeZoneID],"end":["dateTime":ISO8601DateFormatter().string(from:draft.end),"timeZone":draft.timeZoneID]]
        if let rich = draft.scheduling {
            if case .allDay(let first, let last, _) = rich.span {
                func day(_ d: LocalDay) -> String { String(format:"%04d-%02d-%02d",d.year,d.month,d.day) }
                body["start"] = ["date":day(first)]; body["end"] = ["date":day(last)]
            }
            body["location"] = rich.location; body["description"] = rich.notes; body["recurrence"] = rich.recurrenceRules
        }
        return body
    }
    private func decode(_ value: [String:Any]) throws -> GoogleEventRecord { try JSONDecoder().decode(GoogleEventRecord.self,from:JSONSerialization.data(withJSONObject:value)) }
}
#endif
