import Foundation

public struct LoadedWindow: Codable, Equatable, Sendable {
    public let start: Date
    public let end: Date
    public init(start: Date, end: Date) { self.start = start; self.end = end }
    public static func windows(now: Date, month: CalendarMonth, calendar: Calendar = .current) -> [Self] {
        let today = calendar.startOfDay(for: now)
        guard let nearStart = calendar.date(byAdding: .day, value: -7, to: today),
              let nearEnd = calendar.date(byAdding: .day, value: 32, to: today),
              let first = calendar.date(from: DateComponents(year: month.year, month: month.month, day: 1)),
              let next = calendar.date(byAdding: .month, value: 1, to: first) else { return [] }
        if first <= nearEnd && next >= nearStart { return [Self(start: min(first, nearStart), end: max(next, nearEnd))] }
        return [Self(start: nearStart, end: nearEnd), Self(start: first, end: next)]
    }
}
