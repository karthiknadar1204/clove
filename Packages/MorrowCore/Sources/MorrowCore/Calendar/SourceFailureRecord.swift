import Foundation

public struct SourceFailureRecord: Sendable {
    public let sourceID: String
    public let category: RefreshFailure
    public let failedAt: Date
    public init(sourceID: String, category: RefreshFailure, failedAt: Date) {
        self.sourceID = sourceID; self.category = category; self.failedAt = failedAt
    }
}
