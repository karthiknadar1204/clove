import Foundation

public struct AttentionPersistentState: Codable, Equatable, Sendable {
    public var preferences: AttentionPreferences
    public var journal: AttentionJournal
    public init(preferences: AttentionPreferences = AttentionPreferences(), journal: AttentionJournal = AttentionJournal()) {
        self.preferences = preferences; self.journal = journal
    }
}
