import Foundation

public struct LocalDay: Codable, Hashable, Comparable, Sendable {
    public let year: Int
    public let month: Int
    public let day: Int

    public init(year: Int, month: Int, day: Int) throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        guard (1...9999).contains(year), let date = calendar.date(from: DateComponents(year: year, month: month, day: day)),
              calendar.dateComponents([.year, .month, .day], from: date) == DateComponents(year: year, month: month, day: day) else {
            throw LocalDataError.invalidDate
        }
        self.year = year; self.month = month; self.day = day
    }

    public init(containing date: Date, in timeZone: TimeZone) {
        var calendar = Calendar(identifier: .gregorian); calendar.timeZone = timeZone
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        year = parts.year ?? 1970; month = parts.month ?? 1; day = parts.day ?? 1
    }

    public func date(in timeZone: TimeZone) -> Date? {
        var calendar = Calendar(identifier: .gregorian); calendar.timeZone = timeZone
        return calendar.date(from: DateComponents(year: year, month: month, day: day))
    }

    public func adding(days: Int) -> LocalDay? {
        var calendar = Calendar(identifier: .gregorian); calendar.timeZone = .gmt
        guard let date = date(in: .gmt), let result = calendar.date(byAdding: .day, value: days, to: date) else { return nil }
        return LocalDay(containing: result, in: .gmt)
    }

    public static func < (lhs: Self, rhs: Self) -> Bool { (lhs.year, lhs.month, lhs.day) < (rhs.year, rhs.month, rhs.day) }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(year: values.decode(Int.self, forKey: .year), month: values.decode(Int.self, forKey: .month), day: values.decode(Int.self, forKey: .day))
    }
}
