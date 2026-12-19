import Foundation

public enum ZonedDateResolution: Equatable, Sendable {
    case valid(Date)
    case ambiguous(Date, Date)
    case nonexistent
}

public enum ZonedDateResolver {
    public static func calendarDates(start: Date, end: Date, repeatUntil: Date, from oldZone: TimeZone, to newZone: TimeZone)
        -> (start: Date, end: Date, repeatUntil: Date) {
        func localDate(_ date: Date) -> Date {
            LocalDay(containing: date, in: oldZone).date(in: newZone) ?? date
        }
        return (localDate(start), localDate(end), localDate(repeatUntil))
    }

    public static func resolve(day: LocalDay, hour: Int, minute: Int, timeZoneID: String) -> ZonedDateResolution {
        guard (0...23).contains(hour), (0...59).contains(minute),
              let zone = TimeZone(identifier: timeZoneID) else { return .nonexistent }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        guard let midnight = day.date(in: zone) else { return .nonexistent }
        let components = DateComponents(timeZone: zone, year: day.year, month: day.month, day: day.day,
                                        hour: hour, minute: minute, second: 0)
        let beforeDay = midnight.addingTimeInterval(-1)
        guard let first = calendar.nextDate(after: beforeDay, matching: components, matchingPolicy: .strict,
                                            repeatedTimePolicy: .first, direction: .forward),
              let last = calendar.nextDate(after: beforeDay, matching: components, matchingPolicy: .strict,
                                           repeatedTimePolicy: .last, direction: .forward),
              LocalDay(containing: first, in: zone) == day else { return .nonexistent }
        return first == last ? .valid(first) : .ambiguous(first, last)
    }
}
