import Foundation

public struct SourceSnapshot: Codable, Equatable, Sendable {
    public let sourceID: String
    public let sourceName: String
    public let accountID: String
    public var calendars: [SourceCalendar]
    public var events: [CalendarOccurrence]
    public var windows: [LoadedWindow]
    public var lastSuccess: Date
    public var failureCategory: String?
    public init(sourceID: String, sourceName: String, accountID: String, calendars: [SourceCalendar], events: [CalendarOccurrence], windows: [LoadedWindow], lastSuccess: Date, failureCategory: String? = nil) {
        self.sourceID = sourceID; self.sourceName = sourceName; self.accountID = accountID
        self.calendars = calendars; self.events = events; self.windows = windows; self.lastSuccess = lastSuccess; self.failureCategory = failureCategory
    }
}
