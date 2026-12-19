import Foundation

/// Network operations used by the single license-state owner.
public protocol LicenseService: Sendable {
    func activate(_ key: LicenseKey, name: String) async throws -> LicenseActivation
    func validate(_ key: LicenseKey, instanceID: String) async throws -> Bool
    func deactivate(_ key: LicenseKey, instanceID: String) async throws
}
