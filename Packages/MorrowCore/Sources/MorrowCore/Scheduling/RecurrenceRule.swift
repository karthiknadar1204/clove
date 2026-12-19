import Foundation

public struct RecurrenceRule: Codable, Equatable, Sendable {
    public enum Frequency: String, Codable, CaseIterable, Sendable {
        case daily, weekly, monthly, yearly
    }

    public enum End: Codable, Equatable, Sendable {
        case count(Int)
        case until(LocalDay)
    }

    public var frequency: Frequency
    public var interval: Int
    public var weekdays: [Int]
    public var end: End

    public init(frequency: Frequency, interval: Int = 1, weekdays: [Int] = [], end: End) {
        self.frequency = frequency
        self.interval = interval
        self.weekdays = weekdays
        self.end = end
    }

    public func validated() throws -> Self {
        guard (1...99).contains(interval), weekdays.allSatisfy({ (1...7).contains($0) }),
              frequency == .weekly || weekdays.isEmpty else { throw SchedulingError.invalidRecurrence }
        if case .count(let count) = end, !(1...1000).contains(count) { throw SchedulingError.invalidRecurrence }
        var result = self
        result.weekdays = Array(Set(weekdays)).sorted()
        return result
    }

    public func googleRule(start: Date, timeZoneID: String, allDay: Bool = false) throws -> String {
        let rule = try validated()
        guard start.timeIntervalSince1970.isFinite, let zone = TimeZone(identifier: timeZoneID) else {
            throw SchedulingError.invalidTime
        }
        var fields = ["FREQ=\(rule.frequency.rawValue.uppercased())", "INTERVAL=\(rule.interval)"]
        if !rule.weekdays.isEmpty { fields.append("BYDAY=\(rule.weekdays.map { Self.weekdayCodes[$0 - 1] }.joined(separator: ","))") }
        switch rule.end {
        case .count(let count): fields.append("COUNT=\(count)")
        case .until(let day):
            guard day >= LocalDay(containing: start, in: zone) else { throw SchedulingError.invalidRecurrence }
            if allDay {
                fields.append(String(format: "UNTIL=%04d%02d%02d", day.year, day.month, day.day))
            } else {
                guard let next = day.adding(days: 1)?.date(in: zone) else { throw SchedulingError.invalidRecurrence }
                let formatter = Self.formatter("yyyyMMdd'T'HHmmss'Z'")
                fields.append("UNTIL=\(formatter.string(from: next.addingTimeInterval(-1)))")
            }
        }
        return "RRULE:" + fields.joined(separator: ";")
    }

    public func occurrences(start: Date, timeZoneID: String, limit: Int = 8) throws -> [Date] {
        let rule = try validated()
        guard start.timeIntervalSince1970.isFinite, (1...256).contains(limit),
              let zone = TimeZone(identifier: timeZoneID) else { throw SchedulingError.invalidTime }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        calendar.firstWeekday = 2
        let startDay = LocalDay(containing: start, in: zone)
        if case .until(let until) = rule.end, until < startDay { throw SchedulingError.invalidRecurrence }
        let time = calendar.dateComponents([.hour, .minute, .second, .nanosecond], from: start)
        let targetCount: Int
        if case .count(let count) = rule.end { targetCount = min(limit, count) } else { targetCount = limit }
        var values = [start]
        let anchor = startDay.date(in: .gmt)
        guard let anchor else { throw SchedulingError.invalidTime }
        var utcCalendar = Calendar(identifier: .gregorian)
        utcCalendar.timeZone = .gmt
        for period in 0..<10000 {
            if values.count >= targetCount { break }
            var days: [LocalDay] = []
            switch rule.frequency {
            case .daily:
                if let day = startDay.adding(days: period * rule.interval) { days = [day] }
            case .weekly:
                let weekday = calendar.component(.weekday, from: start)
                let mondayOffset = (weekday + 5) % 7
                let selected = rule.weekdays.isEmpty ? [weekday] : rule.weekdays
                days = selected.compactMap { startDay.adding(days: period * rule.interval * 7 - mondayOffset + ($0 + 5) % 7) }.sorted()
            case .monthly, .yearly:
                let component: Calendar.Component = rule.frequency == .monthly ? .month : .year
                if let shifted = utcCalendar.date(byAdding: component, value: period * rule.interval, to: anchor) {
                    let parts = utcCalendar.dateComponents([.year, .month], from: shifted)
                    if let year = parts.year, let month = parts.month,
                       let day = try? LocalDay(year: year, month: month, day: startDay.day) { days = [day] }
                }
            }
            if days.contains(where: { $0.year > 9999 }) { break }
            if days.isEmpty { continue }
            if case .until(let until) = rule.end, days.allSatisfy({ $0 > until }) { break }
            for day in days where day >= startDay {
                if case .until(let until) = rule.end, day > until { continue }
                let resolution = ZonedDateResolver.resolve(day: day, hour: time.hour ?? 0, minute: time.minute ?? 0, timeZoneID: timeZoneID)
                let candidate: Date
                switch resolution {
                case .valid(let date), .ambiguous(let date, _): candidate = date.addingTimeInterval(Double(time.second ?? 0) + Double(time.nanosecond ?? 0) / 1_000_000_000)
                case .nonexistent: continue
                }
                if candidate > start, values.count < targetCount { values.append(candidate) }
            }
        }
        return values
    }

    public static func parseGoogle(_ rules: [String], timeZoneID: String = "UTC") -> Self? {
        guard rules.count == 1, rules[0].hasPrefix("RRULE:"), let zone = TimeZone(identifier: timeZoneID) else { return nil }
        let pairs = rules[0].dropFirst(6).split(separator: ";", omittingEmptySubsequences: false)
        var fields: [String: String] = [:]
        for pair in pairs {
            let pieces = pair.split(separator: "=", omittingEmptySubsequences: false)
            guard pieces.count == 2 else { return nil }
            let key = String(pieces[0])
            guard fields[key] == nil, ["FREQ", "INTERVAL", "BYDAY", "COUNT", "UNTIL"].contains(key) else { return nil }
            fields[key] = String(pieces[1])
        }
        guard let rawFrequency = fields["FREQ"], let frequency = Frequency(rawValue: rawFrequency.lowercased()),
              (fields["COUNT"] == nil) != (fields["UNTIL"] == nil) else { return nil }
        let interval: Int
        if let rawInterval = fields["INTERVAL"] {
            guard let value = Int(rawInterval) else { return nil }
            interval = value
        } else { interval = 1 }
        var weekdays: [Int] = []
        if let rawDays = fields["BYDAY"] {
            for code in rawDays.split(separator: ",", omittingEmptySubsequences: false) {
                guard let index = weekdayCodes.firstIndex(of: String(code)) else { return nil }
                weekdays.append(index + 1)
            }
        }
        let end: End
        if let rawCount = fields["COUNT"], let count = Int(rawCount) { end = .count(count) }
        else if let rawUntil = fields["UNTIL"] {
            if rawUntil.range(of: #"^\d{8}$"#, options: .regularExpression) != nil,
               let year = Int(rawUntil.prefix(4)), let month = Int(rawUntil.dropFirst(4).prefix(2)),
               let day = Int(rawUntil.suffix(2)), let localDay = try? LocalDay(year: year, month: month, day: day) { end = .until(localDay) }
            else if rawUntil.range(of: #"^\d{8}T\d{6}Z$"#, options: .regularExpression) != nil,
                    let date = formatter("yyyyMMdd'T'HHmmss'Z'").date(from: rawUntil) {
                let localDay = LocalDay(containing: date, in: zone)
                guard let next = localDay.adding(days: 1)?.date(in: zone), next.addingTimeInterval(-1) == date else { return nil }
                end = .until(localDay)
            } else { return nil }
        } else { return nil }
        return try? Self(frequency: frequency, interval: interval, weekdays: weekdays, end: end).validated()
    }

    private static let weekdayCodes = ["SU", "MO", "TU", "WE", "TH", "FR", "SA"]

    private static func formatter(_ format: String) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = .gmt
        formatter.dateFormat = format
        formatter.isLenient = false
        return formatter
    }
}
