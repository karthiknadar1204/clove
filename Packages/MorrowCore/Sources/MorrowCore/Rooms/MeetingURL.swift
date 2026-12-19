import Foundation

public struct MeetingURL: Codable, Hashable, Sendable {
    public let value: String
    public init(_ input: String) throws {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        let candidate = trimmed.contains("://") ? trimmed : "https://" + trimmed
        guard var parts = URLComponents(string: candidate), let scheme = parts.scheme?.lowercased(),
              ["http", "https"].contains(scheme), let host = parts.host?.lowercased(), host.contains("."),
              !host.contains(where: \.isWhitespace), parts.user == nil, parts.password == nil else { throw LocalDataError.invalidURL }
        parts.scheme = scheme; parts.host = host
        if parts.port == (scheme == "https" ? 443 : 80) { parts.port = nil }
        guard let url = parts.url else { throw LocalDataError.invalidURL }
        value = url.absoluteString
    }
    public var url: URL? { URL(string: value) }
    public var provider: ProviderKind? { isGoogleMeet ? .google : nil }
    public init(from decoder: any Decoder) throws { try self.init(decoder.singleValueContainer().decode(String.self)) }
    public func encode(to encoder: any Encoder) throws { var container = encoder.singleValueContainer(); try container.encode(value) }
}
