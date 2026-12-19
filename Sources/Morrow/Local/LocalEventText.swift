import Foundation
import MorrowCore

enum LocalEventText {
    static func time(_ event: CalendarOccurrence) -> String {
        if event.span.isAllDay { return "All day" }
        return event.span.start?.formatted(date: .omitted, time: .shortened) ?? ""
    }
    static func span(_ event: CalendarOccurrence) -> String {
        switch event.span {
        case .timed(let start, let end, _):
            let endStyle: Date.FormatStyle.DateStyle = Calendar.current.isDate(start, inSameDayAs: end) ? .omitted : .abbreviated
            return start.formatted(date: .abbreviated, time: .shortened) + " – " + end.formatted(date: endStyle, time: .shortened) + " · " + TimeZone.current.identifier
        case .allDay(let first, let end, _):
            let format = Date.FormatStyle(date: .abbreviated, time: .omitted, timeZone: .gmt)
            let left = first.date(in: .gmt)?.formatted(format) ?? ""
            let right = end.adding(days: -1)?.date(in: .gmt)?.formatted(format) ?? ""
            return left == right ? left + " · All day" : left + " – " + right + " · All day"
        }
    }
}
