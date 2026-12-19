import Foundation

public struct CalendarMonth: Equatable, Sendable {
    public let year: Int
    public let month: Int

    public init(year: Int, month: Int) {
        self.year = year
        self.month = month
    }

    public var cells: [Int?] {
        let calendar = Calendar(identifier: .gregorian)
        guard let date = calendar.date(from: DateComponents(year: year, month: month, day: 1)),
              let days = calendar.range(of: .day, in: .month, for: date) else { return [] }
        let offset = (calendar.component(.weekday, from: date) + 5) % 7
        let count = ((offset + days.count + 6) / 7) * 7
        return (0..<count).map { index in
            let day = index - offset + 1
            return days.contains(day) ? day : nil
        }
    }

    public func adding(months: Int) -> Self {
        let total = year * 12 + month - 1 + months
        let newYear = Int(floor(Double(total) / 12))
        return Self(year: newYear, month: total - newYear * 12 + 1)
    }
}
