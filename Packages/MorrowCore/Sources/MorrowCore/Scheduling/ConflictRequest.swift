import Foundation

public struct ConflictRequest: Sendable {
    private static let maximumWindows = 8
    private static let maximumWindowLength: TimeInterval = 93 * 86_400
    private static let maximumOccurrences = 255

    public let windows: [LoadedWindow]
    let slots: [Range<Date>]
    let truncatedAfter: Int?
    private let span: EventSpan
    private let recurrence: RecurrenceRule?

    public init(span: EventSpan, recurrence: RecurrenceRule?) throws {
        guard span.valid, let start = span.start, let end = span.end, start < end else {
            throw SchedulingError.invalidTime
        }
        self.span = span
        self.recurrence = recurrence
        let expanded = try Self.expand(span, start: start, end: end, recurrence: recurrence)
        var windows: [LoadedWindow] = []
        var checked: [Range<Date>] = []
        for slot in expanded.prefix(Self.maximumOccurrences) {
            let from = slot.lowerBound.addingTimeInterval(-3600)
            let until = slot.upperBound.addingTimeInterval(2 * 86_400)
            guard until.timeIntervalSince(from) <= Self.maximumWindowLength else { throw SchedulingError.invalidTime }
            if let previous = windows.last, until.timeIntervalSince(previous.start) <= Self.maximumWindowLength {
                windows[windows.count - 1] = LoadedWindow(start: previous.start, end: until)
            } else {
                guard windows.count < Self.maximumWindows else { break }
                windows.append(LoadedWindow(start: from, end: until))
            }
            checked.append(slot)
        }
        let expected = if case .count(let count) = recurrence?.end { count } else { expanded.count }
        truncatedAfter = checked.count < expected ? checked.count : nil
        slots = checked
        self.windows = windows
    }

    private static func expand(_ span: EventSpan, start: Date, end: Date, recurrence: RecurrenceRule?) throws -> [Range<Date>] {
        guard let recurrence else { return [start..<end] }
        let limit = maximumOccurrences + 1
        switch span {
        case .timed(_, _, let zone):
            let duration = end.timeIntervalSince(start)
            return try recurrence.occurrences(start: start, timeZoneID: zone, limit: limit).map {
                $0..<$0.addingTimeInterval(duration)
            }
        case .allDay(let first, let exclusiveEnd, let zoneID):
            guard let anchor = first.date(in: .gmt), let last = exclusiveEnd.date(in: .gmt),
                  let zone = TimeZone(identifier: zoneID) else { throw SchedulingError.invalidTime }
            let days = Int(last.timeIntervalSince(anchor) / 86_400)
            return try recurrence.occurrences(start: anchor, timeZoneID: "UTC", limit: limit).map {
                let day = LocalDay(containing: $0, in: .gmt)
                guard let first = day.date(in: zone), let last = day.adding(days: days)?.date(in: zone), last > first else {
                    throw SchedulingError.invalidTime
                }
                return first..<last
            }
        }
    }

    func alternativeSlots(at date: Date) -> [Range<Date>]? {
        guard case let .timed(start, end, zoneID) = span else { return nil }
        let until = date.addingTimeInterval(end.timeIntervalSince(start))
        guard let recurrence else { return [date..<until] }
        guard let zone = TimeZone(identifier: zoneID),
              LocalDay(containing: start, in: zone) == LocalDay(containing: date, in: zone),
              let shifted = try? Self.expand(span, start: date, end: until, recurrence: recurrence),
              shifted.count == slots.count,
              zip(shifted, slots).allSatisfy({ LocalDay(containing: $0.lowerBound, in: zone) == LocalDay(containing: $1.lowerBound, in: zone) })
        else { return nil }
        return shifted
    }
}
