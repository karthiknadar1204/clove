import Foundation

public struct AttentionPreferences: Codable, Equatable, Sendable {
    public static let leadTimes = [0, 2, 5, 10, 15]
    public static let snoozeTimes = [1, 2, 5]
    public var systemEnabled = false
    public var leadMinutes = 5
    public var snoozeMinutes = 2
    public var sound = false
    public var fullScreen = false
    public var paused = false
    public var autoOpenCalendars = Set<String>()
    public var cancelCountdown = true

    public init() {}

    public func validated() throws -> Self {
        guard Self.leadTimes.contains(leadMinutes), Self.snoozeTimes.contains(snoozeMinutes),
              autoOpenCalendars.allSatisfy({ !$0.isEmpty }) else { throw AttentionError.invalidPreferences }
        return self
    }
}

public enum AttentionError: String, Error, Sendable {
    case invalidPreferences, invalidEvent
}
