import Foundation

public actor GoogleCalendarConnectionAPI {
    private let transport: any ProviderHTTPTransport
    public init(transport: any ProviderHTTPTransport = EphemeralProviderHTTPTransport()) { self.transport = transport }

    public func inspect(accessToken: String) async throws -> ProviderProfile {
        struct Identity: Decodable { let sub: String; let email: String; let email_verified: Bool }
        struct List: Decodable { let items: [Calendar]?; let nextPageToken: String? }
        struct Calendar: Decodable {
            struct Conference: Decodable { let allowedConferenceSolutionTypes: [String]? }
            let id: String; let summary: String?; let accessRole: String?; let deleted: Bool?; let timeZone: String?; let conferenceProperties: Conference?
        }
        let identity: Identity = try await get("https://openidconnect.googleapis.com/v1/userinfo", token: accessToken)
        guard !identity.sub.isEmpty, !identity.email.isEmpty, identity.email_verified else { throw ProviderError.invalidResponse }
        var calendars: [ProviderCalendar] = []
        var page: String?
        var pages: Set<String> = []
        var pageCount = 0
        repeat {
            var parts = URLComponents(string: "https://www.googleapis.com/calendar/v3/users/me/calendarList")!
            parts.queryItems = [URLQueryItem(name: "maxResults", value: "250"), URLQueryItem(name: "fields", value: "items(id,summary,accessRole,deleted,timeZone,conferenceProperties),nextPageToken")]
            if let page { parts.queryItems?.append(URLQueryItem(name: "pageToken", value: page)) }
            let list: List = try await get(parts.url!.absoluteString, token: accessToken)
            calendars += (list.items ?? []).filter { $0.deleted != true && ["owner", "writer", "reader", "writerWithoutPrivateAccess"].contains($0.accessRole ?? "") }.map { ProviderCalendar(id: $0.id, name: $0.summary ?? "Calendar", accessRole: $0.accessRole, timeZoneID: $0.timeZone, supportsMeet: $0.conferenceProperties?.allowedConferenceSolutionTypes?.contains("hangoutsMeet")) }
            page = list.nextPageToken
            pageCount += 1
            guard pageCount <= 16, page.map({ pages.insert($0).inserted }) ?? true, calendars.count <= 2_000 else { throw ProviderError.invalidResponse }
        } while page != nil
        guard Set(calendars.map(\.id)).count == calendars.count else { throw ProviderError.invalidResponse }
        if let first = calendars.first {
            var parts = URLComponents(string: "https://www.googleapis.com/calendar/v3/calendars")!
            var url = parts.url!.appendingPathComponent(first.id).appendingPathComponent("events")
            parts = URLComponents(url: url, resolvingAgainstBaseURL: false)!
            parts.queryItems = [URLQueryItem(name: "maxResults", value: "1"), URLQueryItem(name: "timeMin", value: ISO8601DateFormatter().string(from: .now)), URLQueryItem(name: "fields", value: "kind")]
            url = parts.url!
            struct Probe: Decodable { let kind: String }
            let probe: Probe = try await get(url.absoluteString, token: accessToken)
            guard probe.kind == "calendar#events" else { throw ProviderError.invalidResponse }
        }
        return ProviderProfile(subject: identity.sub, email: identity.email, calendars: calendars)
    }

    private func get<T: Decodable>(_ url: String, token: String) async throws -> T {
        var request = URLRequest(url: URL(string: url)!)
        request.setValue("Bearer " + token, forHTTPHeaderField: "Authorization")
        let data = try await send(request)
        guard let result = try? JSONDecoder().decode(T.self, from: data) else { throw ProviderError.invalidResponse }
        return result
    }

    public func revoke(token: String) async throws {
        var request = URLRequest(url: URL(string: "https://oauth2.googleapis.com/revoke")!)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        var body = URLComponents(); body.queryItems = [URLQueryItem(name: "token", value: token)]
        request.httpBody = body.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B").data(using: .utf8)
        _ = try await send(request)
    }

    private func send(_ request: URLRequest) async throws -> Data {
        do {
            let response = try await transport.send(request)
            let data = response.data
            guard data.count < 2_000_000 else { throw ProviderError.invalidResponse }
            if request.url?.path == "/revoke", response.statusCode == 400,
               let body = try? JSONSerialization.jsonObject(with: data) as? [String: String], body["error"] == "invalid_token" { return Data() }
            switch response.statusCode {
            case 200..<300: return data
            case 401: throw ProviderError.revoked
            case 403: throw ProviderError.missingPermission
            default: throw ProviderError.offline
            }
        } catch is CancellationError { throw CancellationError() }
        catch let error as ProviderError { throw error }
        catch { if Task.isCancelled { throw CancellationError() }; throw ProviderError.offline }
    }
}

public struct ProviderHTTPResponse: Sendable {
    public let data: Data
    public let statusCode: Int
    public let url: URL?
    public init(data: Data, statusCode: Int, url: URL? = nil) { self.data = data; self.statusCode = statusCode; self.url = url }
}

public protocol ProviderHTTPTransport: Sendable {
    func send(_ request: URLRequest) async throws -> ProviderHTTPResponse
}

public actor EphemeralProviderHTTPTransport: ProviderHTTPTransport {
    private let session: URLSession
    public init() {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 30
        configuration.timeoutIntervalForResource = 45
        configuration.urlCache = nil; configuration.httpCookieStorage = nil
        session = URLSession(configuration: configuration, delegate: GoogleRedirectPolicy(), delegateQueue: nil)
    }
    public func send(_ request: URLRequest) async throws -> ProviderHTTPResponse {
        let (data, response) = try await session.data(for: request)
        guard let response = response as? HTTPURLResponse else { throw ProviderError.invalidResponse }
        return ProviderHTTPResponse(data: data, statusCode: response.statusCode, url: response.url)
    }
}
