import Foundation

public struct ProviderOccurrenceIdentity: Codable, Hashable, Sendable {
    public let provider: String
    public let account: String
    public let calendar: String
    public let event: String
    public let originalStart: Date
    public init(provider: String, account: String, calendar: String, event: String, originalStart: Date) {
        self.provider = provider; self.account = account; self.calendar = calendar; self.event = event; self.originalStart = originalStart
    }
}
