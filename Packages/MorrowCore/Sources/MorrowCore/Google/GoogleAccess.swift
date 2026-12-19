import Foundation

/// An account-bound access grant. Token descriptions are always redacted.
public struct GoogleAccess: Sendable, CustomStringConvertible, CustomDebugStringConvertible {
    public let connection: ProviderConnection
    let token: String
    init(connection: ProviderConnection, token: String) { self.connection = connection; self.token = token }
    public var description: String { "GoogleAccess(<redacted>)" }
    public var debugDescription: String { description }
}
