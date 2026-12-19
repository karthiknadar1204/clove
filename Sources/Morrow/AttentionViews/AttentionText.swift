import Foundation
import MorrowCore

enum AttentionText {
    static func title(_ event: AttentionEvent, privateTitles: Bool) -> String {
        guard privateTitles else { return event.title }
        return event.isAllDay ? "All-day event" : "Your meeting is about to start."
    }

    static func interval(_ event: AttentionEvent) -> String {
        if let zone = event.allDayTimeZone {
            var format = Date.FormatStyle(date: .abbreviated, time: .omitted)
            format.timeZone = zone
            let first = event.start.formatted(format)
            let last = event.end.addingTimeInterval(-1).formatted(format)
            return first == last ? first : first + " – " + last
        }
        return event.start.formatted(date: .abbreviated, time: .shortened) + " – " + event.end.formatted(date: Calendar.current.isDate(event.start, inSameDayAs: event.end) ? .omitted : .abbreviated, time: .shortened)
    }

    static func countdown(to date: Date, now: Date) -> String {
        let seconds = max(0, Int(ceil(date.timeIntervalSince(now))))
        if seconds >= 3600 { return String(format: "%d:%02d:%02d", seconds / 3600, (seconds / 60) % 60, seconds % 60) }
        return String(format: "%02d:%02d", seconds / 60, seconds % 60)
    }

    static func lead(to date: Date, now: Date) -> String {
        let seconds = Int(ceil(date.timeIntervalSince(now)))
        if seconds <= 0 { return "Scheduled now" }
        if seconds < 60 { return "Starts in less than a minute" }
        let minutes = Int(ceil(Double(seconds) / 60))
        if minutes >= 60, minutes.isMultiple(of: 60) {
            let hours = minutes / 60
            return "Starts in \(hours) \(hours == 1 ? "hour" : "hours")"
        }
        if minutes > 60 { return "Starts in \(minutes / 60) hr \(minutes % 60) min" }
        return "Starts in \(minutes) \(minutes == 1 ? "minute" : "minutes")"
    }

    static func remaining(until date: Date, now: Date) -> String {
        let seconds = max(0, Int(ceil(date.timeIntervalSince(now))))
        if seconds == 0 { return "Scheduled time ended" }
        let minutes = Int(ceil(Double(seconds) / 60))
        return "\(minutes) \(minutes == 1 ? "minute" : "minutes") left"
    }
}
