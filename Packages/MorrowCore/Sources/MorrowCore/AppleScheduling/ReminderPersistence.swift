import Foundation

public struct ReminderWorkspaceDraft: Codable, Equatable, Sendable {
    public var draft: ReminderDraft
    public var dueDateFallback: Date
    public init(draft: ReminderDraft, dueDateFallback: Date) { self.draft = draft; self.dueDateFallback = dueDateFallback }
}

public struct ReminderCreateRecord: Codable, Equatable, Sendable {
    public var operationID: String
    public var draft: ReminderDraft
    public var result: ReminderItem?
    public init(operationID: String = UUID().uuidString, draft: ReminderDraft, result: ReminderItem? = nil) {
        self.operationID = operationID; self.draft = draft; self.result = result
    }
}

extension LocalStore {
    public func saveReminderWorkspaceDraft(_ draft: ReminderWorkspaceDraft) throws {
        try database.execute("INSERT INTO drafts(id,payload,updated_at) VALUES('apple-reminder-draft',?,?) ON CONFLICT(id) DO UPDATE SET payload=excluded.payload,updated_at=excluded.updated_at",
                             [.text(try encode(draft)), .number(Date().timeIntervalSince1970)])
    }
    public func reminderWorkspaceDraft() throws -> ReminderWorkspaceDraft? {
        guard let row = try database.query("SELECT payload FROM drafts WHERE id='apple-reminder-draft'").first else { return nil }
        return try decode(row["payload"]?.string)
    }
    public func saveReminderCreateRecord(_ record: ReminderCreateRecord) throws {
        try database.execute("INSERT INTO drafts(id,payload,updated_at) VALUES('apple-reminder-operation',?,?) ON CONFLICT(id) DO UPDATE SET payload=excluded.payload,updated_at=excluded.updated_at",
                             [.text(try encode(record)), .number(Date().timeIntervalSince1970)])
    }
    public func reminderCreateRecord() throws -> ReminderCreateRecord? {
        guard let row = try database.query("SELECT payload FROM drafts WHERE id='apple-reminder-operation'").first else { return nil }
        return try decode(row["payload"]?.string)
    }
    public func clearReminderCreateRecord() throws {
        try database.execute("DELETE FROM drafts WHERE id='apple-reminder-operation'")
    }
}
