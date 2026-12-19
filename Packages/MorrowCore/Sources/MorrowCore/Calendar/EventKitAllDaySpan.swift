import Foundation

public enum EventKitAllDaySpan {
    public static func make(start: Date, inclusiveEnd: Date, timeZoneID: String) -> EventSpan? {
        guard let zone = TimeZone(identifier: timeZoneID),
              let end = LocalDay(containing: inclusiveEnd, in: zone).adding(days: 1) else { return nil }
        let span = EventSpan.allDay(start: LocalDay(containing: start, in: zone), exclusiveEnd: end, timeZoneID: timeZoneID)
        return span.valid ? span : nil
    }
}
