import Foundation

public enum EventSpan: Codable, Equatable, Sendable {
    case timed(start: Date, end: Date, timeZoneID: String)
    case allDay(start: LocalDay, exclusiveEnd: LocalDay, timeZoneID: String)

    public var isAllDay: Bool { if case .allDay = self { true } else { false } }
    public var start: Date? {
        switch self {
        case .timed(let start, _, _): start
        case .allDay(let day, _, let zone): day.date(in: TimeZone(identifier: zone) ?? .current)
        }
    }
    public var end: Date? {
        switch self {
        case .timed(_, let end, _): end
        case .allDay(_, let day, let zone): day.date(in: TimeZone(identifier: zone) ?? .current)
        }
    }
    public var valid: Bool {
        switch self {
        case .timed(let start, let end, let zone): start.timeIntervalSince1970.isFinite && end.timeIntervalSince1970.isFinite && end >= start && TimeZone(identifier: zone) != nil
        case .allDay(let start, let end, let zone): end > start && TimeZone(identifier: zone) != nil
        }
    }
    public func overlaps(day: LocalDay, in timeZone: TimeZone) -> Bool {
        switch self {
        case .allDay(let first, let end, _): return first <= day && day < end
        case .timed(let start, let end, _):
            guard let dayStart = day.date(in: timeZone), let next = day.adding(days: 1)?.date(in: timeZone) else { return false }
            return start < next && (end > dayStart || (end == start && start >= dayStart))
        }
    }
}
