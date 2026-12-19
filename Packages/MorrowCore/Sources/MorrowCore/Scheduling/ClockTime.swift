import Foundation

public struct ClockTime: Equatable, Sendable {
    public let hour: Int
    public let minute: Int

    public init?(_ text: String) {
        guard text.utf8.count == 5, Self.editingText(text) == text,
              let hour = Int(text.prefix(2)), let minute = Int(text.suffix(2)) else { return nil }
        self.hour = hour
        self.minute = minute
    }

    public static func display(_ instant: Date, in zone: TimeZone) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        return String(format: "%02d:%02d", calendar.component(.hour, from: instant), calendar.component(.minute, from: instant))
    }

    public static func editingText(_ input: String) -> String? {
        guard input.utf8.count <= 5, input.allSatisfy({ $0 == ":" || ($0.isASCII && $0.isNumber) }) else { return nil }
        if input.isEmpty { return "" }
        let parts = input.split(separator: ":", omittingEmptySubsequences: false)
        guard parts.count <= 2 else { return nil }
        let hours = parts.count == 2 ? parts[0] : input.prefix(2)
        guard (1...2).contains(hours.count), let hour = Int(hours), hour < 24 else { return nil }
        if parts.count == 1 && input.count <= 2 { return input }
        let minutes = parts.count == 2 ? parts[1] : input.dropFirst(2)
        guard minutes.count <= 2, minutes.first.map({ $0 <= "5" }) ?? true else { return nil }
        return (hours.count == 1 ? "0" : "") + hours + ":" + minutes
    }
}
