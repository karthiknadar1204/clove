import Foundation

/// Public presentation state, with no full key, instance ID, or customer data.
public struct LicenseSnapshot: Equatable, Sendable {
    public enum Status: String, Sendable { case unlicensed, active, offline, recheck, invalid, wrongProduct, deviceLimit, activationUnknown, deactivationUnknown, storageUnavailable }
    public let status: Status
    public let maskedKey: String?
    public let lastValidatedAt: Date?
    public let offlineUntil: Date?
    public let hasActivation: Bool
    public let failure: LicenseFailure?
    public var canUseApp: Bool { status == .active || status == .offline }

    public func permitsUse(at date: Date) -> Bool {
        guard canUseApp, hasActivation, let lastValidatedAt, let offlineUntil else { return false }
        return date >= lastValidatedAt && date < offlineUntil
    }

    public init(status: Status = .unlicensed, maskedKey: String? = nil, lastValidatedAt: Date? = nil, offlineUntil: Date? = nil, hasActivation: Bool = false, failure: LicenseFailure? = nil) {
        self.status = status; self.maskedKey = maskedKey; self.lastValidatedAt = lastValidatedAt; self.offlineUntil = offlineUntil; self.hasActivation = hasActivation; self.failure = failure
    }
}
