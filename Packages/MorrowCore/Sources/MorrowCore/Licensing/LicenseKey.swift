import Foundation

/// A validated input value whose textual descriptions are always redacted.
public struct LicenseKey: Codable, Equatable, Sendable, CustomStringConvertible, CustomDebugStringConvertible {
    let value: String
    public init(_ input: String) throws {
        let value = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty, value.utf8.count <= 512, !value.unicodeScalars.contains(where: { CharacterSet.whitespacesAndNewlines.contains($0) || CharacterSet.controlCharacters.contains($0) }) else { throw LicenseFailure.invalidKey }
        self.value = value
    }
    public var description: String { "LicenseKey(<redacted>)" }
    public var debugDescription: String { description }
    var masked: String { "•••• " + value.suffix(4) }
    public init(from decoder: any Decoder) throws { try self.init(decoder.singleValueContainer().decode(String.self)) }
    public func encode(to encoder: any Encoder) throws { var value = encoder.singleValueContainer(); try value.encode(self.value) }
}
