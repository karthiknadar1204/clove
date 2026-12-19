import Foundation

extension LocalStore {
    public func attentionState() throws -> AttentionPersistentState {
        guard let row = try database.query("SELECT payload FROM reminder_state WHERE occurrence_id='phase09-v1'").first else { return AttentionPersistentState() }
        let state: AttentionPersistentState = try decode(row["payload"]?.string)
        _ = try state.preferences.validated()
        return state
    }

    public func saveAttentionState(_ state: AttentionPersistentState) throws {
        try Task.checkCancellation()
        _ = try state.preferences.validated()
        try database.execute("INSERT INTO reminder_state(occurrence_id,payload) VALUES('phase09-v1',?) ON CONFLICT(occurrence_id) DO UPDATE SET payload=excluded.payload", [.text(try encode(state))])
    }
}
