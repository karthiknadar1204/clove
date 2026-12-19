#if DEBUG
import Foundation
import MorrowCore

/// Explicit volatile UI fixture; never included in Release or used as a Keychain fallback.
actor DevelopmentLicenseClient: LicenseService {
    let configuration: LicenseConfiguration
    private var active = true
    private var validations = 0
    init(configuration: LicenseConfiguration) { self.configuration = configuration }
    func activate(_ key: LicenseKey, name: String) throws -> LicenseActivation {
        if key == (try? LicenseKey("fixture-limit")) { throw LicenseFailure.deviceLimit }
        if key == (try? LicenseKey("fixture-timeout")) { throw LicenseFailure.network }
        if key != (try? LicenseKey("fixture-valid")) { throw LicenseFailure.invalidKey }
        active = true
        return LicenseActivation(businessID: configuration.businessID, productID: configuration.productID, licenseID: "fixture-license", instanceID: "fixture-instance")
    }
    func validate(_ key: LicenseKey, instanceID: String) throws -> Bool {
        validations += 1
        if validations > 1, ProcessInfo.processInfo.arguments.contains("--license-validation-offline") { throw LicenseFailure.network }
        if validations > 1, ProcessInfo.processInfo.arguments.contains("--license-validation-revoked") { active = false }
        return active
    }
    func deactivate(_ key: LicenseKey, instanceID: String) throws {
        active = false
        if ProcessInfo.processInfo.arguments.contains("--license-deactivation-timeout") { throw LicenseFailure.network }
    }
}
#endif
