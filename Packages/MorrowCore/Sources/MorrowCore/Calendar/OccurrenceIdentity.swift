import Foundation

public struct OccurrenceIdentity: Codable, Hashable, Sendable {
    public let sourceID: String
    public let accountID: String
    public let calendarID: String
    public let providerEventID: String
    public let originalStart: Date
    public let originalDay: LocalDay?
    public init(sourceID: String, accountID: String, calendarID: String, providerEventID: String, originalStart: Date, originalDay: LocalDay? = nil) {
        self.sourceID = sourceID; self.accountID = accountID; self.calendarID = calendarID
        self.providerEventID = providerEventID; self.originalStart = originalStart; self.originalDay = originalDay
    }
    public var key: String {
        [sourceID, accountID, calendarID, providerEventID, originalDay.map { "day/\($0.year)/\($0.month)/\($0.day)" } ?? "instant/\(originalStart.timeIntervalSinceReferenceDate)"]
            .map { Data($0.utf8).base64EncodedString() }.joined(separator: ".")
    }
}
