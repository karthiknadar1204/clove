import Foundation

/// Optional richer payload keeps Phase 06 persisted operations decodable.
public struct GoogleScheduleFields: Codable, Equatable, Sendable {
    public var span: EventSpan
    public var location: String
    public var notes: String
    public var conference: SchedulingConference
    public var recurrenceRules: [String]
    public var scope: SchedulingEditScope
    public var replaceGuests: Bool
    public var localReminder: EventReminder?
    public init(span: EventSpan, location: String = "", notes: String = "", conference: SchedulingConference = .googleMeet,
                recurrenceRules: [String] = [], scope: SchedulingEditScope = .occurrence, replaceGuests: Bool = false) {
        self.span = span; self.location = location; self.notes = notes; self.conference = conference
        self.recurrenceRules = recurrenceRules; self.scope = scope; self.replaceGuests = replaceGuests
    }
}
