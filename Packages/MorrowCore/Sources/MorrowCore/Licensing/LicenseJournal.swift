import Foundation

enum LicenseJournal: Codable, Sendable {
    enum State: String, Codable { case needsValidation, checking, verified, invalid, deactivating, wrongProduct }
    case activating(key: LicenseKey, name: String, configuration: LicenseConfiguration)
    case grant(LicenseGrant, State)
}
