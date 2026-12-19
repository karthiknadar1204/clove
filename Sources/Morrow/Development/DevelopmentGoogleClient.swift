#if DEBUG
import Foundation
import MorrowCore

@MainActor
final class DevelopmentGoogleClient: GoogleAuthorizing {
    private var index = 0
    func authorize(scopes: Set<String>, loginHint: String?) async throws -> ProviderTokens {
        let arguments = ProcessInfo.processInfo.arguments
        let upgradingEditing = loginHint != nil && scopes.contains(GoogleScopes.ownedEvents)
        let wait = arguments.contains("--provider-waits") || (upgradingEditing && arguments.contains("--google-edit-waits"))
        try await Task.sleep(for: .seconds(wait ? 180 : 1))
        try Task.checkCancellation()
        if arguments.contains("--provider-denied") { throw ProviderError.denied }
        index += 1
        let granted = upgradingEditing && arguments.contains("--google-partial-edit-grant") ? GoogleScopes.required : scopes
        return ProviderTokens(accessToken: "controlled-" + (arguments.contains("--google-test-backend") && loginHint == "two@example.test" ? "two-" : "") + String(index), refreshToken: "controlled-refresh-\(index)", expiresAt: Date().addingTimeInterval(3600), scopes: granted)
    }
    func cancel() {}
    func refresh(_ tokens: ProviderTokens) async throws -> ProviderTokens { tokens }
    func inspect(accessToken: String) async throws -> ProviderProfile {
        if ProcessInfo.processInfo.arguments.contains("--provider-revoked") { throw ProviderError.revoked }
        let suffix = (accessToken.hasSuffix("2") || accessToken.contains("-two-")) ? "two" : "one"
        return ProviderProfile(subject: "controlled-subject-" + suffix, email: "\(suffix)@example.test", calendars: [ProviderCalendar(id: "primary", name: "Test calendar", accessRole: "owner", timeZoneID: TimeZone.current.identifier, supportsMeet: true)])
    }
    func revoke(token: String) async throws {}
}
#endif
