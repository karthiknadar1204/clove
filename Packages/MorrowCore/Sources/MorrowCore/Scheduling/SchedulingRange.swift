import Foundation

public struct SchedulingRange: Equatable, Sendable {
    public private(set) var span: EventSpan?
    public private(set) var issue: String?
    public private(set) var ambiguousStarts: [Date] = []
    public private(set) var ambiguousEnds: [Date] = []

    public init(startDay: LocalDay, endDay: LocalDay, startClock: String, endClock: String,
                timeZoneID: String, allDay: Bool, chosenStart: Date?, chosenEnd: Date?) {
        guard TimeZone(identifier: timeZoneID) != nil else {
            issue = "Choose a valid time zone."
            return
        }
        guard endDay >= startDay else {
            issue = "The end date can’t be before the start date."
            return
        }

        let candidate: EventSpan
        if allDay {
            guard let exclusiveEnd = endDay.adding(days: 1), exclusiveEnd.year <= 9999 else {
                issue = "Choose an earlier end date."
                return
            }
            candidate = .allDay(start: startDay, exclusiveEnd: exclusiveEnd, timeZoneID: timeZoneID)
        } else {
            let start = Endpoint("start", day: startDay, clock: startClock, zone: timeZoneID, choice: chosenStart)
            let end = Endpoint("end", day: endDay, clock: endClock, zone: timeZoneID, choice: chosenEnd)
            ambiguousStarts = start.choices
            ambiguousEnds = end.choices
            guard let first = start.instant, let last = end.instant else {
                issue = start.issue ?? end.issue
                return
            }
            guard last > first else {
                issue = "Choose a later end time or a later end date."
                return
            }
            candidate = .timed(start: first, end: last, timeZoneID: timeZoneID)
        }
        guard Self.isWithinDurationLimit(candidate, timedDays: 7) else {
            issue = allDay ? "All-day events can span up to 31 days." : "Timed events can last up to 7 days."
            return
        }
        span = candidate
    }

    static func isWithinDurationLimit(_ span: EventSpan, timedDays: Int) -> Bool {
        switch span {
        case let .allDay(start, end, _):
            guard let days = dayCount(from: start, to: end) else { return false }
            return (1...31).contains(days)
        case let .timed(start, end, _):
            return end > start && end.timeIntervalSince(start) <= Double(timedDays) * 86_400
        }
    }

    public static func durationLabel(for span: EventSpan) -> String {
        switch span {
        case let .allDay(start, end, _):
            guard let days = dayCount(from: start, to: end), days > 0 else { return "—" }
            return quantity(days, unit: "day")
        case let .timed(start, end, _):
            guard end > start, let minutes = Int(exactly: (end.timeIntervalSince(start) / 60).rounded(.down)) else { return "—" }
            if minutes == 0 { return "Less than a minute" }
            return [(minutes / 1440, "day"), (minutes / 60 % 24, "hour"), (minutes % 60, "minute")]
                .filter { $0.0 > 0 }
                .map { quantity($0.0, unit: $0.1) }
                .joined(separator: ", ")
        }
    }

    private static func quantity(_ count: Int, unit: String) -> String {
        "\(count) \(unit)" + (count == 1 ? "" : "s")
    }

    private static func dayCount(from start: LocalDay, to exclusiveEnd: LocalDay) -> Int? {
        guard let first = start.date(in: .gmt), let last = exclusiveEnd.date(in: .gmt) else { return nil }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return calendar.dateComponents([.day], from: first, to: last).day
    }

    private struct Endpoint {
        var instant: Date?
        var choices: [Date] = []
        var issue: String?

        init(_ name: String, day: LocalDay, clock: String, zone: String, choice: Date?) {
            guard let time = ClockTime(clock) else {
                issue = "Enter the \(name) time in 24-hour format."
                return
            }
            switch ZonedDateResolver.resolve(day: day, hour: time.hour, minute: time.minute, timeZoneID: zone) {
            case .valid(let date):
                instant = date
            case .nonexistent:
                issue = "The \(name) time is skipped when clocks move forward. Choose a different time."
            case let .ambiguous(first, last):
                choices = [first, last]
                guard let choice, choices.contains(choice) else {
                    issue = "The \(name) time occurs twice. Choose which one to use."
                    return
                }
                instant = choice
            }
        }
    }
}
