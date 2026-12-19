import Foundation

public struct QuickAddValue: Equatable, Sendable {
    public let title: String
    public let start: Date
    public let end: Date
    public let timeZoneID: String

    public init(title: String, start: Date, end: Date, timeZoneID: String) {
        self.title = title
        self.start = start
        self.end = end
        self.timeZoneID = timeZoneID
    }
}

public enum QuickAddResult: Equatable, Sendable {
    case parsed(QuickAddValue)
    case ambiguous([QuickAddValue])
    case unsupported(String)
}

public enum QuickAddParser {
    public static func parse(_ text: String, reference: Date, timeZoneID: String) -> QuickAddResult {
        guard text.count <= 1000, reference.timeIntervalSince1970.isFinite,
              let zone = TimeZone(identifier: timeZoneID) else {
            return .unsupported("Choose a valid time zone and a shorter phrase.")
        }
        let input = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let pattern = #"^(.+?)\s+(today|tomorrow|on \d{4}-\d{2}-\d{2}|on \d{1,2}/\d{1,2})\s+at\s+(\d{1,2}(?::\d{2})?\s*(?:am|pm)|\d{1,2}:\d{2})\s+for\s+(\d{1,4})(m|h)$"#
        guard let expression = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]),
              let match = expression.firstMatch(in: input, range: NSRange(input.startIndex..., in: input)) else {
            return .unsupported("Use a title followed by today, tomorrow, or on YYYY-MM-DD, at a time, for 30m or 1h.")
        }
        func capture(_ index: Int) -> String {
            guard let range = Range(match.range(at: index), in: input) else { return "" }
            return String(input[range])
        }
        let title = capture(1).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty, title.count <= 500, !title.contains("\n"),
              let duration = Int(capture(4)), duration > 0,
              let clock = clock(capture(3)) else { return .unsupported("Check the title, time, and duration.") }
        let minutes = duration * (capture(5).lowercased() == "h" ? 60 : 1)
        guard minutes <= 1440 else { return .unsupported("Quick add supports durations up to 24 hours.") }
        let dayText = capture(2).lowercased()
        let today = LocalDay(containing: reference, in: zone)
        var days: [LocalDay] = []
        if dayText == "today" { days = [today] }
        else if dayText == "tomorrow", let tomorrow = today.adding(days: 1) { days = [tomorrow] }
        else {
            let rawDate = dayText.dropFirst(3)
            if rawDate.contains("-") {
                let parts = rawDate.split(separator: "-").compactMap { Int($0) }
                if parts.count == 3, let day = try? LocalDay(year: parts[0], month: parts[1], day: parts[2]) { days = [day] }
            } else {
                let parts = rawDate.split(separator: "/").compactMap { Int($0) }
                if parts.count == 2 {
                    if let monthFirst = try? LocalDay(year: today.year, month: parts[0], day: parts[1]) { days.append(monthFirst) }
                    if let dayFirst = try? LocalDay(year: today.year, month: parts[1], day: parts[0]), !days.contains(dayFirst) { days.append(dayFirst) }
                }
            }
        }
        guard !days.isEmpty else { return .unsupported("That date does not exist.") }
        var values: [QuickAddValue] = []
        for day in days {
            let starts: [Date]
            switch ZonedDateResolver.resolve(day: day, hour: clock.hour, minute: clock.minute, timeZoneID: timeZoneID) {
            case .valid(let date): starts = [date]
            case .ambiguous(let first, let last): starts = [first, last]
            case .nonexistent:
                if days.count > 1 { return .unsupported("That numeric date is ambiguous and one choice has a missing local time. Use YYYY-MM-DD and choose another time if needed.") }
                continue
            }
            values.append(contentsOf: starts.map { QuickAddValue(title: title, start: $0, end: $0.addingTimeInterval(Double(minutes) * 60), timeZoneID: timeZoneID) })
        }
        guard let value = values.first else { return .unsupported("That local time does not exist because the clocks change. Choose another time.") }
        return values.count == 1 ? .parsed(value) : .ambiguous(values)
    }

    private static func clock(_ text: String) -> (hour: Int, minute: Int)? {
        let text = text.lowercased().replacingOccurrences(of: " ", with: "")
        let isMorning = text.hasSuffix("am")
        let isAfternoon = text.hasSuffix("pm")
        let digits = isMorning || isAfternoon ? String(text.dropLast(2)) : text
        let parts = digits.split(separator: ":").compactMap { Int($0) }
        guard let hour = parts.first, (1...2).contains(parts.count) else { return nil }
        let minute = parts.count == 2 ? parts[1] : 0
        guard (0...59).contains(minute) else { return nil }
        if isMorning || isAfternoon {
            guard (1...12).contains(hour) else { return nil }
            return (hour % 12 + (isAfternoon ? 12 : 0), minute)
        }
        guard parts.count == 2, (0...23).contains(hour) else { return nil }
        return (hour, minute)
    }
}
