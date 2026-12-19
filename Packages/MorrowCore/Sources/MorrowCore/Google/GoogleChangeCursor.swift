/// The next complete change cursor and whether any IDs changed.
public struct GoogleChangeCursor: Sendable {
    public let next: String
    public let changed: Bool
    public init(next: String, changed: Bool) { self.next = next; self.changed = changed }
}
