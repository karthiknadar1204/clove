import Foundation

public enum EventReminder: Codable, Hashable, Sendable {
    case off
    case minutesBefore(Int)
    case day(daysBefore: Int, hour: Int, minute: Int)

    public func fireDate(for span: EventSpan) -> Date? {
        switch (self, span) {
        case (.minutesBefore(let minutes), .timed(let start, _, _)):
            guard (0...1440).contains(minutes) else { return nil }
            return start.addingTimeInterval(-Double(minutes) * 60)
        case (.day(let offset, let hour, let minute), .allDay(let first, _, let zone)):
            guard (0...7).contains(offset), let day = first.adding(days: -offset) else { return nil }
            switch ZonedDateResolver.resolve(day: day, hour: hour, minute: minute, timeZoneID: zone) {
            case .valid(let date), .ambiguous(let date, _): return date
            case .nonexistent: return nil
            }
        default:
            return nil
        }
    }
}
