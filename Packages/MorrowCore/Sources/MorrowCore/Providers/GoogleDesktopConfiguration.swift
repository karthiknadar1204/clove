import Foundation

public struct GoogleDesktopConfiguration: Codable, Sendable, CustomStringConvertible {
    public let clientID: String
    public let clientSecret: String?
    public var description: String { "GoogleDesktopConfiguration(<redacted>)" }
    public static let credentialReference = "google-desktop-client-v1"
    public static func parse(_ data: Data) throws -> Self {
        struct File: Decodable { let installed: Installed }
        struct Installed: Decodable { let client_id: String; let client_secret: String?; let auth_uri: String; let token_uri: String }
        guard data.count < 64_000, let file = try? JSONDecoder().decode(File.self, from: data),
              file.installed.client_id.hasSuffix(".apps.googleusercontent.com"),
              file.installed.auth_uri == "https://accounts.google.com/o/oauth2/auth" || file.installed.auth_uri == "https://accounts.google.com/o/oauth2/v2/auth",
              file.installed.token_uri == "https://oauth2.googleapis.com/token" else { throw ProviderError.configuration }
        return Self(clientID: file.installed.client_id, clientSecret: file.installed.client_secret)
    }
}
