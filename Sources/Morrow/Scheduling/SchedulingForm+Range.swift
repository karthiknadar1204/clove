import Foundation
import MorrowCore

extension SchedulingForm {
    private var zone: TimeZone { TimeZone(identifier: timeZoneID) ?? .current }

    var range: SchedulingRange {
        SchedulingRange(startDay: LocalDay(containing: date, in: zone),
                        endDay: LocalDay(containing: endDay, in: zone),
                        startClock: clock, endClock: endClock ?? "", timeZoneID: timeZoneID,
                        allDay: allDay, chosenStart: chosenStart, chosenEnd: chosenEnd)
    }

    mutating func moveStart(to newDate: Date) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let offset = calendar.dateComponents([.day], from: calendar.startOfDay(for: date),
                                              to: calendar.startOfDay(for: newDate)).day ?? 0
        date = newDate
        endDay = calendar.date(byAdding: .day, value: offset, to: endDay) ?? newDate
        chosenStart = nil
        chosenEnd = nil
        if !allDay && endWasEdited != true { suggestEnd() }
    }

    mutating func setAllDay(_ enabled: Bool) {
        guard enabled != allDay else { return }
        if enabled {
            timedZoneID = timeZoneID
        } else if let timedZoneID {
            timeZoneID = timedZoneID
            self.timedZoneID = nil
        }
        allDay = enabled
    }

    mutating func restoreEndIfNeeded() {
        guard endClock == nil else { return }
        if allDay {
            endClock = "09:30"
            endWasEdited = true
        } else {
            suggestEnd()
        }
    }

    mutating func suggestEnd() {
        guard let time = ClockTime(clock), (1...10080).contains(durationMinutes) else { return }
        let start: Date
        switch ZonedDateResolver.resolve(day: LocalDay(containing: date, in: zone), hour: time.hour,
                                         minute: time.minute, timeZoneID: timeZoneID) {
        case .valid(let value): start = value
        case .ambiguous(let first, let last):
            guard let chosenStart, [first, last].contains(chosenStart) else { return }
            start = chosenStart
        case .nonexistent: return
        }
        let end = start.addingTimeInterval(Double(durationMinutes) * 60)
        endDay = end
        endClock = ClockTime.display(end, in: zone)
        chosenEnd = end
    }

    mutating func setTimedRange(start: Date, end: Date, explicitEnd: Bool) {
        allDay = false
        timedZoneID = nil
        date = start
        endDay = end
        clock = ClockTime.display(start, in: zone)
        endClock = ClockTime.display(end, in: zone)
        chosenStart = start
        chosenEnd = end
        endWasEdited = explicitEnd
        durationMinutes = Int(end.timeIntervalSince(start) / 60)
    }

    mutating func loadSpan(_ span: EventSpan) {
        switch span {
        case .timed(let start, let end, let zoneID):
            timeZoneID = zoneID
            setTimedRange(start: start, end: end, explicitEnd: true)
        case .allDay(let first, let exclusiveEnd, let zoneID):
            timeZoneID = zoneID
            allDay = true
            date = first.date(in: zone) ?? date
            endDay = exclusiveEnd.adding(days: -1)?.date(in: zone) ?? date
            clock = "09:00"
            endClock = "09:30"
            endWasEdited = true
            chosenStart = nil
            chosenEnd = nil
            timedZoneID = nil
        }
    }
}
