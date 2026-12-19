import Foundation
import Testing
@testable import MorrowCore

actor ScriptedHTTP: ProviderHTTPTransport {
    private var responses: [ProviderHTTPResponse]
    private var requests: [URLRequest] = []
    init(_ values: [(Int, String)]) { responses = values.map { ProviderHTTPResponse(data: Data($0.1.utf8), statusCode: $0.0) } }
    func send(_ request: URLRequest) throws -> ProviderHTTPResponse {
        requests.append(request)
        guard !responses.isEmpty else { throw ProviderError.invalidResponse }
        return responses.removeFirst()
    }
    func recorded() -> [URLRequest] { requests }
}

struct GoogleConnectionAPITests {
    private let identity = #"{"sub":"stable-subject","email":"one@example.test","email_verified":true}"#
    @Test func paginatedCalendarReadChecksEventsWithoutFetchingPrivateEventFields() async throws {
        let http = ScriptedHTTP([(200, identity), (200, #"{"items":[{"id":"first@example.test","summary":"Work","accessRole":"owner"}],"nextPageToken":"page2"}"#),
            (200, #"{"items":[{"id":"freebusy","accessRole":"freeBusyReader"},{"id":"second","summary":"Home","accessRole":"reader"},{"id":"limited","summary":"Shared","accessRole":"writerWithoutPrivateAccess"}]}"#), (200, #"{"kind":"calendar#events"}"#)])
        let profile = try await GoogleCalendarConnectionAPI(transport: http).inspect(accessToken: "header-only-secret")
        #expect(profile.subject == "stable-subject" && profile.calendars.map(\.id) == ["first@example.test", "second", "limited"])
        let requests = await http.recorded()
        #expect(requests.count == 4)
        #expect(requests.allSatisfy { $0.httpMethod == "GET" && $0.value(forHTTPHeaderField: "Authorization") == "Bearer header-only-secret" && !$0.url!.absoluteString.contains("header-only-secret") })
        let eventQuery = URLComponents(url: requests[3].url!, resolvingAgainstBaseURL: false)?.queryItems
        #expect(eventQuery?.first { $0.name == "fields" }?.value == "kind")
        #expect(eventQuery?.first { $0.name == "maxResults" }?.value == "1")
    }

    @Test(arguments: [(401, ProviderError.revoked), (403, .missingPermission), (503, .offline)])
    func httpErrorsBecomeSafeCategories(input: (Int, ProviderError)) async {
        let http = ScriptedHTTP([(input.0, "private error description must never surface")])
        await #expect(throws: input.1) { try await GoogleCalendarConnectionAPI(transport: http).inspect(accessToken: "unused") }
    }

    @Test func unverifiedIdentityAndMalformedResponseNeverCreateAnAccount() async {
        let http = ScriptedHTTP([(200, #"{"sub":"s","email":"one@example.test","email_verified":false}"#)])
        await #expect(throws: ProviderError.invalidResponse) { try await GoogleCalendarConnectionAPI(transport: http).inspect(accessToken: "unused") }
        #expect(await http.recorded().count == 1)
    }

    @Test func repeatedPageTokenIsBoundedAndRejected() async {
        let page = #"{"items":[],"nextPageToken":"repeated"}"#
        let http = ScriptedHTTP([(200, identity), (200, page), (200, page)])
        await #expect(throws: ProviderError.invalidResponse) { try await GoogleCalendarConnectionAPI(transport: http).inspect(accessToken: "unused") }
        #expect(await http.recorded().count == 3)
    }

    @Test func noReadableCalendarsIsAnHonestEmptyConnection() async throws {
        let http = ScriptedHTTP([(200, identity), (200, #"{"items":[]}"#)])
        let profile = try await GoogleCalendarConnectionAPI(transport: http).inspect(accessToken: "unused")
        #expect(profile.calendars.isEmpty)
        #expect(await http.recorded().count == 2)
    }

    @Test func revokeUsesPostBodyAndAlreadyRevokedIsIdempotent() async throws {
        let http = ScriptedHTTP([(400, #"{"error":"invalid_token"}"#)])
        try await GoogleCalendarConnectionAPI(transport: http).revoke(token: "refresh+secret&value")
        let request = try #require(await http.recorded().first)
        #expect(request.httpMethod == "POST")
        #expect(request.url?.query == nil)
        #expect(request.httpBody == Data("token=refresh%2Bsecret%26value".utf8))
        #expect(request.value(forHTTPHeaderField: "Content-Type") == "application/x-www-form-urlencoded")
    }

    @Test func desktopConfigOnlyAcceptsInstalledGoogleClients() throws {
        let desktop = #"{"installed":{"client_id":"test.apps.googleusercontent.com","client_secret":"public-desktop-value","auth_uri":"https://accounts.google.com/o/oauth2/auth","token_uri":"https://oauth2.googleapis.com/token"}}"#
        let parsed = try GoogleDesktopConfiguration.parse(Data(desktop.utf8))
        #expect(parsed.clientID == "test.apps.googleusercontent.com")
        #expect(!String(describing: parsed).contains("public-desktop-value"))
        #expect(throws: ProviderError.configuration) { try GoogleDesktopConfiguration.parse(Data(desktop.replacingOccurrences(of: "installed", with: "web").utf8)) }
        #expect(throws: ProviderError.configuration) { try GoogleDesktopConfiguration.parse(Data(desktop.replacingOccurrences(of: "oauth2.googleapis.com", with: "example.test").utf8)) }
    }
}
