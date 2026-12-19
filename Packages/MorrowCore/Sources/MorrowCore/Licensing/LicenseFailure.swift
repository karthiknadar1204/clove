import Foundation

/// Safe failure categories. Raw HTTP bodies and license keys never form messages.
public enum LicenseFailure: String, Error, Codable, Sendable, CustomStringConvertible {
    case invalidKey, wrongProduct, deviceLimit, network, unavailable, malformedResponse
    case storage, signing, activationUnknown, deactivationUnknown, busy, configuration
    case clockRollback, verificationRequired, mustDeactivateExisting, canceled

    public var description: String { "LicenseFailure(" + rawValue + ")" }
    public var message: String {
        switch self {
        case .invalidKey: "The key is not valid. Check it, or recover your original Dodo key."
        case .wrongProduct: "This key belongs to another product or business. It cannot unlock Morrow."
        case .deviceLimit: "This key has reached its two-Mac activation limit. Deactivate an accessible Mac or request recovery help."
        case .network: "Dodo could not be reached. A previous successful check may allow bounded offline access."
        case .unavailable: "Dodo could not verify the license. Try a deliberate check again."
        case .malformedResponse: "Dodo's response could not be verified. No access was granted from it."
        case .storage: "Secure license storage is unavailable. Your calendars, saved links, and drafts are kept."
        case .signing: "This development build needs Apple Development signing before its license can be stored in Keychain."
        case .activationUnknown: "The activation result is unknown. Do not activate again yet; it may have used a slot. Recover it through Dodo support records."
        case .deactivationUnknown: "Deactivation has not been confirmed. The activation reference is kept. Check its status before trying again."
        case .busy: "Another license operation is in progress."
        case .configuration: "This build needs the Morrow Dodo test product configuration. Live payments are disabled."
        case .clockRollback: "The Mac's clock changed backwards. Verify the license online before continuing."
        case .verificationRequired: "An online license check is required. Your local app data is kept."
        case .mustDeactivateExisting: "Deactivate this Mac's existing license before replacing it with another key."
        case .canceled: "The license check was canceled."
        }
    }
}
