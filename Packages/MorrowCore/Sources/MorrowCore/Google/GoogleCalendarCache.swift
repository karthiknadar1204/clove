import Foundation

/// A cursor and complete bounded display snapshot committed together.
public struct GoogleCalendarCache: Codable, Equatable, Sendable {
    public static let currentRecordVersion = 3
    public let recordVersion: Int?
    public let connectionID: String
    public let calendarID: String
    public let revision: String
    public let cursor: String
    public let snapshot: SourceSnapshot
    public init(connectionID: String, calendarID: String, cursor: String, snapshot: SourceSnapshot, recordVersion: Int? = Self.currentRecordVersion) {
        self.recordVersion = recordVersion
        self.connectionID = connectionID; self.calendarID = calendarID; revision = UUID().uuidString; self.cursor = cursor; self.snapshot = snapshot
    }
}
