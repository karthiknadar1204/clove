import Foundation
import EventKit
import MorrowCore

enum AppleRecurrence {
    static func native(_ rule: RecurrenceRule, timeZone: TimeZone) throws -> EKRecurrenceRule {
        let rule = try rule.validated()
        let frequency: EKRecurrenceFrequency
        switch rule.frequency {
        case .daily: frequency = .daily
        case .weekly: frequency = .weekly
        case .monthly: frequency = .monthly
        case .yearly: frequency = .yearly
        }
        let end: EKRecurrenceEnd
        switch rule.end {
        case .count(let count): end = EKRecurrenceEnd(occurrenceCount: count)
        case .until(let day):
            guard let next = day.adding(days: 1)?.date(in: timeZone) else { throw SchedulingError.invalidRecurrence }
            end = EKRecurrenceEnd(end: next.addingTimeInterval(-1))
        }
        let weekdays = rule.weekdays.compactMap { EKWeekday(rawValue: $0) }.map { EKRecurrenceDayOfWeek($0) }
        return EKRecurrenceRule(recurrenceWith: frequency, interval: rule.interval,
                                daysOfTheWeek: weekdays.isEmpty ? nil : weekdays, daysOfTheMonth: nil,
                                monthsOfTheYear: nil, weeksOfTheYear: nil, daysOfTheYear: nil,
                                setPositions: nil, end: end)
    }

    static func value(_ rules: [EKRecurrenceRule]?, timeZone: TimeZone, anchor: Date? = nil) -> RecurrenceRule? {
        var calendar = Calendar(identifier: .gregorian); calendar.timeZone = timeZone
        let monthDay = anchor.map { calendar.component(.day, from: $0) }
        let month = anchor.map { calendar.component(.month, from: $0) }
        guard let rules, rules.count == 1, let rule = rules.first,
              rule.calendarIdentifier == "gregorian", let end = rule.recurrenceEnd,
              (rule.daysOfTheMonth ?? []).isEmpty || rule.daysOfTheMonth?.map(\.intValue) == monthDay.map({ [$0] }),
              (rule.monthsOfTheYear ?? []).isEmpty || rule.monthsOfTheYear?.map(\.intValue) == month.map({ [$0] }),
              (rule.weeksOfTheYear ?? []).isEmpty, (rule.daysOfTheYear ?? []).isEmpty,
              (rule.setPositions ?? []).isEmpty,
              (rule.daysOfTheWeek ?? []).allSatisfy({ $0.weekNumber == 0 }) else { return nil }
        let frequency: RecurrenceRule.Frequency
        switch rule.frequency {
        case .daily: frequency = .daily
        case .weekly: frequency = .weekly
        case .monthly: frequency = .monthly
        case .yearly: frequency = .yearly
        @unknown default: return nil
        }
        let ruleEnd: RecurrenceRule.End
        if end.occurrenceCount > 0 { ruleEnd = .count(end.occurrenceCount) }
        else if let date = end.endDate { ruleEnd = .until(LocalDay(containing: date, in: timeZone)) }
        else { return nil }
        return try? RecurrenceRule(frequency: frequency, interval: rule.interval,
                                  weekdays: (rule.daysOfTheWeek ?? []).map { $0.dayOfTheWeek.rawValue },
                                  end: ruleEnd).validated()
    }

    static func fingerprint(_ rules: [EKRecurrenceRule]?) -> [String] {
        (rules ?? []).map { rule in
            [String(rule.frequency.rawValue), String(rule.interval), rule.calendarIdentifier,
             String(rule.firstDayOfTheWeek), (rule.daysOfTheWeek ?? []).map { "\($0.dayOfTheWeek.rawValue)/\($0.weekNumber)" }.joined(separator: ","),
             (rule.daysOfTheMonth ?? []).map(\.stringValue).joined(separator: ","),
             (rule.monthsOfTheYear ?? []).map(\.stringValue).joined(separator: ","),
             (rule.weeksOfTheYear ?? []).map(\.stringValue).joined(separator: ","),
             (rule.daysOfTheYear ?? []).map(\.stringValue).joined(separator: ","),
             (rule.setPositions ?? []).map(\.stringValue).joined(separator: ","), String(describing: rule.recurrenceEnd?.endDate),
             String(describing: rule.recurrenceEnd?.occurrenceCount)].joined(separator: "|")
        }
    }
}
