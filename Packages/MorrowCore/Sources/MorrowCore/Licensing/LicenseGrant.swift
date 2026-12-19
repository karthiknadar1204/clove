import Foundation

struct LicenseGrant: Codable, Sendable {
    let key: LicenseKey
    let activation: LicenseActivation
    let configuration: LicenseConfiguration
    var lastSuccess: Date?
    var observed: LicenseClockSample
}
