import Foundation
import MorrowCore

extension SchedulingForm {
    var localReminder: EventReminder? {
        guard allDay else { return timedReminder }
        guard let reminderDaysBefore, let time = ClockTime(reminderClock ?? "09:00") else { return .off }
        return .day(daysBefore: reminderDaysBefore, hour: time.hour, minute: time.minute)
    }

    var reminderIssue: String? {
        guard allDay, reminderDaysBefore != nil else { return nil }
        guard ClockTime(reminderClock ?? "09:00") != nil else { return "Enter a reminder time." }
        guard let span = range.span, localReminder?.fireDate(for: span) == nil else { return nil }
        return "Choose another reminder time. The clock skips this time."
    }

    mutating func loadReminder(_ rule: EventReminder?) {
        reminderDaysBefore = nil
        reminderClock = nil
        timedReminder = nil
        switch rule {
        case .day(let offset, let hour, let minute) where allDay:
            reminderDaysBefore = offset
            reminderClock = String(format: "%02d:%02d", hour, minute)
        case .minutesBefore, .off:
            if !allDay { timedReminder = rule }
        default: break
        }
    }
}

extension EventReminder {
    var label: String {
        switch self {
        case .off: "None"
        case .minutesBefore(0): "At start"
        case .minutesBefore(60): "1 hour before"
        case .minutesBefore(1440): "1 day before"
        case .minutesBefore(let minutes): "\(minutes) minutes before"
        case .day(let days, let hour, let minute):
            Self.dayLabel(days) + " at " + String(format: "%02d:%02d", hour, minute)
        }
    }

    static func dayLabel(_ days: Int) -> String {
        switch days {
        case 0: "On the day"
        case 1: "1 day before"
        case 7: "1 week before"
        default: "\(days) days before"
        }
    }
}
