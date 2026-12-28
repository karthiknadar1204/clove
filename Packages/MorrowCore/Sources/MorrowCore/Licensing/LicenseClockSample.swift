import Foundation

/// A wall-clock and uptime observation used to detect local clock rollback.
public struct LicenseClockSample: Codable, Equatable, Sendable {
    public let wall: Date
    public let uptime: TimeInterval
    public init(wall: Date, uptime: TimeInterval) { self.wall = wall; self.uptime = uptime }
    func hasRollback(since previous: Self) -> Bool {
        let wallDelta = wall.timeIntervalSince(previous.wall)
        if wallDelta < -5 { return true }
        return uptime >= previous.uptime && wallDelta + 5 < uptime - previous.uptime
    }

    func canDeferValidation(since attempt: Self) -> Bool {
        uptime >= attempt.uptime &&
            uptime - attempt.uptime < LicenseConfiguration.validationInterval &&
            wall.timeIntervalSince(attempt.wall) < LicenseConfiguration.validationInterval &&
            !hasRollback(since: attempt)
    }
}
