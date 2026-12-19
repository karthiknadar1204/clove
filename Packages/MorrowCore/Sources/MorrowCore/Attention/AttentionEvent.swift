import Foundation

public struct AttentionEvent: Codable, Equatable, Identifiable, Sendable {
    public var id: String
    public var aliases: Set<String>
    public var calendarKeys: Set<String>
    public var title: String
    public var calendarLabel: String
    public var start: Date
    public var end: Date
    public var meetURL: MeetingURL?
    public var fresh: Bool
    public var reminder: EventReminder?
    public var allDayTimeZone: TimeZone?

    public var isAllDay: Bool { allDayTimeZone != nil }

    public init(id: String, aliases: Set<String>, calendarKeys: Set<String>, title: String, calendarLabel: String,
                start: Date, end: Date, meetURL: MeetingURL? = nil, fresh: Bool) {
        self.id = id; self.aliases = aliases; self.calendarKeys = calendarKeys
        self.title = title; self.calendarLabel = calendarLabel; self.start = start; self.end = end
        self.meetURL = meetURL; self.fresh = fresh
    }

    public func validated() throws -> Self {
        guard !id.isEmpty, !aliases.isEmpty, aliases.allSatisfy({ !$0.isEmpty }), !calendarKeys.isEmpty,
              calendarKeys.allSatisfy({ !$0.isEmpty }), start.timeIntervalSince1970.isFinite,
              end.timeIntervalSince1970.isFinite, end > start, meetURL?.isGoogleMeet != false else { throw AttentionError.invalidEvent }
        return self
    }

    public func reminderDate(leadMinutes: Int) -> Date? {
        if let zone = allDayTimeZone {
            guard case .day = reminder else { return nil }
            return reminder?.fireDate(for: .allDay(start: LocalDay(containing: start, in: zone),
                                                   exclusiveEnd: LocalDay(containing: end, in: zone),
                                                   timeZoneID: zone.identifier))
        }
        let rule = reminder ?? .minutesBefore(leadMinutes)
        return rule.fireDate(for: .timed(start: start, end: end, timeZoneID: TimeZone.gmt.identifier))
    }
}
