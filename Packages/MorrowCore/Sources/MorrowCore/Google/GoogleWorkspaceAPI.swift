import Foundation

/// Trusted Google REST endpoints. No automatic mutation retry or browser scraping.
public struct GoogleWorkspaceAPI: GoogleWorkspaceClient {
    private let transport: any ProviderHTTPTransport
    public init(transport: any ProviderHTTPTransport = EphemeralProviderHTTPTransport()) { self.transport = transport }

    private func calendarURL(_ calendar: String, event: String? = nil, query: [URLQueryItem] = []) throws -> URL {
        func segment(_ value: String) throws -> String {
            guard !value.isEmpty, value.utf8.count < 2048, let encoded = value.addingPercentEncoding(withAllowedCharacters: CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._~")) else { throw ProviderError.invalidEvent }
            return encoded
        }
        var parts = URLComponents(string: "https://www.googleapis.com")!
        parts.percentEncodedPath = "/calendar/v3/calendars/" + (try segment(calendar)) + "/events" + (try event.map { "/" + (try segment($0)) } ?? "")
        parts.queryItems = query.isEmpty ? nil : query
        guard let url = parts.url else { throw ProviderError.invalidEvent }; return url
    }
    public func changes(calendarID: String, cursor: String?, token: String) async throws -> GoogleChangeCursor {
        struct Page: Decodable {
            struct Item: Decodable { let id: String }
            let items: [Item]?; let nextPageToken: String?; let nextSyncToken: String?
        }
        var next: String?, seen = Set<String>(), pages = 0, changed = false
        repeat {
            var query = [URLQueryItem(name: "singleEvents", value: "false"), URLQueryItem(name: "showDeleted", value: "true"), URLQueryItem(name: "maxResults", value: "2500"), URLQueryItem(name: "fields", value: "items(id),nextPageToken,nextSyncToken")]
            if let cursor { query.append(URLQueryItem(name: "syncToken", value: cursor)) }
            if let next { query.append(URLQueryItem(name: "pageToken", value: next)) }
            let page: Page = try await request(try calendarURL(calendarID, query: query), token: token)
            guard (page.items ?? []).allSatisfy({ !$0.id.isEmpty }) else { throw ProviderError.invalidResponse }
            changed = changed || !(page.items ?? []).isEmpty
            pages += 1; next = page.nextPageToken
            guard pages <= 64, next.map({ !$0.isEmpty && $0.utf8.count <= 16384 && seen.insert($0).inserted }) ?? true else { throw ProviderError.invalidResponse }
            if next == nil {
                guard let final = page.nextSyncToken, !final.isEmpty, final.utf8.count <= 16384 else { throw ProviderError.invalidResponse }
                return GoogleChangeCursor(next: final, changed: changed)
            }
        } while next != nil
        throw ProviderError.invalidResponse
    }
    public func events(calendarID: String, windows: [LoadedWindow], timeZone: String, token: String) async throws -> [GoogleEventRecord] {
        struct Page: Decodable { let items: [GoogleEventRecord]?; let nextPageToken: String? }
        guard (1...2).contains(windows.count), windows.allSatisfy({ $0.end > $0.start && $0.end.timeIntervalSince($0.start) <= 93 * 86400 }), TimeZone(identifier: timeZone) != nil else { throw ProviderError.invalidEvent }
        var result: [String: GoogleEventRecord] = [:]
        for window in windows {
            var next: String?, seen = Set<String>(), pages = 0
            repeat {
                var query = [URLQueryItem(name: "singleEvents", value: "true"), URLQueryItem(name: "showDeleted", value: "true"), URLQueryItem(name: "maxResults", value: "2500"), URLQueryItem(name: "timeMin", value: ISO8601DateFormatter().string(from: window.start)), URLQueryItem(name: "timeMax", value: ISO8601DateFormatter().string(from: window.end)), URLQueryItem(name: "timeZone", value: timeZone), URLQueryItem(name: "fields", value: "items(id,iCalUID,etag,summary,status,start,end,originalStartTime,recurringEventId,location,description,hangoutLink,conferenceData,htmlLink,extendedProperties,organizer,attendees,transparency),nextPageToken")]
                if let next { query.append(URLQueryItem(name: "pageToken", value: next)) }
                let page: Page = try await request(try calendarURL(calendarID, query: query), token: token)
                for event in page.items ?? [] { guard !event.id.isEmpty else { throw ProviderError.invalidResponse }; result[event.id] = event }
                next = page.nextPageToken; pages += 1
                guard pages <= 32, result.count <= 50000, next.map({ !$0.isEmpty && $0.utf8.count <= 16384 && seen.insert($0).inserted }) ?? true else { throw ProviderError.invalidResponse }
            } while next != nil
        }
        return result.values.sorted { $0.id < $1.id }
    }
    public func createSpace(token: String) async throws -> GoogleMeetSpace {
        struct Response: Decodable { let name: String; let meetingUri: String }
        let space: Response = try await request(URL(string: "https://meet.googleapis.com/v2/spaces")!, method: "POST", body: Data("{}".utf8), token: token)
        guard space.name.hasPrefix("spaces/"), let link = try? MeetingURL(space.meetingUri), link.isGoogleMeet else { throw ProviderError.invalidResponse }
        return GoogleMeetSpace(name: space.name, link: link)
    }
    public func insert(_ operation: GoogleCreationOperation, token: String) async throws -> GoogleEventRecord {
        guard let draft = operation.draft, let id = operation.eventID else { throw ProviderError.invalidEvent }
        _ = try draft.validated()
        var body = fields(draft)
        body["id"] = id
        body["extendedProperties"] = ["private": ["morrowOperation": operation.id]]
        if draft.scheduling?.conference ?? .googleMeet == .googleMeet { body["conferenceData"] = conferenceRequest(operation.id) }
        if !draft.guests.isEmpty { body["attendees"] = draft.guests.map { ["email": $0] } }
        let url = try calendarURL(draft.calendarID, query: [URLQueryItem(name: "conferenceDataVersion", value: "1"), URLQueryItem(name: "sendUpdates", value: draft.guests.isEmpty ? "none" : "all")])
        return try await request(url, method: "POST", body: JSONSerialization.data(withJSONObject: body), token: token)
    }
    public func event(calendarID: String, eventID: String, token: String) async throws -> GoogleEventRecord {
        try await request(try calendarURL(calendarID, event: eventID), token: token)
    }
    public func patch(_ operation: GoogleCreationOperation, token: String) async throws -> GoogleEventRecord {
        guard let draft = operation.draft, let event = operation.event, let etag = event.etag,
              !etag.isEmpty, etag.utf8.count <= 512, !etag.unicodeScalars.contains(where: CharacterSet.controlCharacters.contains) else { throw ProviderError.changedEvent }
        _ = try draft.validated()
        let notify = draft.scheduling != nil && draft.invitationsConfirmed ? "all" : "none"
        let url = try calendarURL(draft.calendarID, event: event.id, query: [URLQueryItem(name: "conferenceDataVersion", value: "1"), URLQueryItem(name: "sendUpdates", value: operation.kind == .conferenceRepair ? "none" : notify)])
        var body = fields(draft, editing: event)
        if operation.kind == .conferenceRepair { body = ["conferenceData": conferenceRequest(operation.id)] }
        else if let rich = draft.scheduling {
            guard event.canEditConference else { throw ProviderError.unsupported }
            if rich.conference == .googleMeet, event.meetLink == nil { body["conferenceData"] = conferenceRequest(operation.id) }
            if rich.conference != .googleMeet, event.meetLink != nil { body["conferenceData"] = NSNull() }
            if rich.replaceGuests { body["attendees"] = draft.guests.map { ["email": $0] } }
        }
        return try await request(url, method: "PATCH", body: JSONSerialization.data(withJSONObject: body), token: token, etag: etag)
    }
    public func delete(_ operation: GoogleCreationOperation, token: String) async throws {
        guard let draft = operation.draft, let event = operation.event, let etag = event.etag,
              !etag.isEmpty, !etag.unicodeScalars.contains(where: CharacterSet.controlCharacters.contains) else { throw ProviderError.changedEvent }
        _ = try await raw(try calendarURL(draft.calendarID, event: event.id, query: [URLQueryItem(name: "sendUpdates", value: draft.invitationsConfirmed ? "all" : "none")]), method: "DELETE", token: token, etag: etag)
    }
    private func conferenceRequest(_ id: String) -> [String: Any] {
        ["createRequest": ["requestId": id, "conferenceSolutionKey": ["type": "hangoutsMeet"]]]
    }
    private func fields(_ draft: GoogleEventDraft, editing: GoogleEventRecord? = nil) -> [String: Any] {
        var result: [String: Any] = ["summary": draft.title, "start": ["dateTime": ISO8601DateFormatter().string(from: draft.start), "timeZone": draft.timeZoneID], "end": ["dateTime": ISO8601DateFormatter().string(from: draft.end), "timeZone": draft.timeZoneID]]
        if let rich = draft.scheduling {
            if case .allDay(let start, let end, _) = rich.span {
                func day(_ value: LocalDay) -> String { String(format: "%04d-%02d-%02d", value.year, value.month, value.day) }
                result["start"] = ["date": day(start)]; result["end"] = ["date": day(end)]
            }
            result["location"] = rich.location
            var notes = rich.notes
            if case .existing(let link) = rich.conference, !notes.contains(link.value) { notes += (notes.isEmpty ? "" : "\n") + link.value }
            result["description"] = notes
            if editing?.recurringEventId == nil { result["recurrence"] = rich.recurrenceRules }
        }
        return result
    }
    private func request<T: Decodable>(_ url: URL, method: String = "GET", body: Data? = nil, token: String, etag: String? = nil) async throws -> T {
        let data = try await raw(url, method: method, body: body, token: token, etag: etag)
        guard let result = try? JSONDecoder().decode(T.self, from: data) else { throw ProviderError.invalidResponse }
        return result
    }
    private func raw(_ url: URL, method: String = "GET", body: Data? = nil, token: String, etag: String? = nil) async throws -> Data {
        guard url.scheme == "https", ["www.googleapis.com", "meet.googleapis.com"].contains(url.host) else { throw ProviderError.invalidResponse }
        var request = URLRequest(url: url); request.httpMethod = method; request.httpBody = body
        request.setValue("Bearer " + token, forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if body != nil { request.setValue("application/json", forHTTPHeaderField: "Content-Type") }
        if let etag { request.setValue(etag, forHTTPHeaderField: "If-Match") }
        let response: ProviderHTTPResponse
        do { response = try await transport.send(request) }
        catch is CancellationError { throw ProviderError.cancelled }
        catch { throw error as? ProviderError ?? .offline }
        guard response.data.count < 8_000_000, response.url?.host == url.host, response.url?.scheme == "https", response.url?.path == url.path else { throw ProviderError.invalidResponse }
        switch response.statusCode {
        case 200..<300: return response.data
        case 401: throw ProviderError.revoked
        case 403:
            let text = String(data: response.data, encoding: .utf8) ?? ""
            throw text.contains("rateLimitExceeded") || text.contains("userRateLimitExceeded") ? ProviderError.quota : .missingPermission
        case 404: throw ProviderError.notFound
        case 409: throw ProviderError.conflict
        case 410: throw method == "GET" && url.path.hasSuffix("/events") ? ProviderError.cursorExpired : .notFound
        case 412: throw ProviderError.changedEvent
        case 429: throw ProviderError.quota
        case 400: throw ProviderError.invalidEvent
        default: throw ProviderError.offline
        }
    }
}
