import Foundation

public enum ReminderPermission: String, Equatable, Sendable {
    case notDetermined, granted, denied, restricted
}

public struct ReminderList: Identifiable, Equatable, Sendable {
    public var id: String
    public var title: String
    public var source: String
    public init(id: String, title: String, source: String) { self.id = id; self.title = title; self.source = source }
}

public struct ReminderDraft: Codable, Equatable, Sendable {
    public var listID: String
    public var title: String
    public var notes: String
    public var dueDate: Date?
    public var timeZoneID: String
    public var priority: Int
    public var recurrence: RecurrenceRule?
    public init(listID: String = "", title: String = "", notes: String = "", dueDate: Date? = nil,
                timeZoneID: String = TimeZone.current.identifier, priority: Int = 0, recurrence: RecurrenceRule? = nil) {
        self.listID = listID; self.title = title; self.notes = notes; self.dueDate = dueDate
        self.timeZoneID = timeZoneID; self.priority = priority; self.recurrence = recurrence
    }
    public func validated() throws -> Self {
        guard !listID.isEmpty, !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              title.count <= 500, notes.count <= 20000, [0, 1, 5, 9].contains(priority),
              TimeZone(identifier: timeZoneID) != nil,
              dueDate?.timeIntervalSince1970.isFinite != false,
              recurrence == nil || dueDate != nil else { throw SchedulingError.invalidDraft }
        if let recurrence, let dueDate { _ = try recurrence.occurrences(start: dueDate, timeZoneID: timeZoneID, limit: 1) }
        var copy = self; copy.title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        return copy
    }
}

public struct ReminderItem: Identifiable, Codable, Equatable, Sendable {
    public var id: String
    public var draft: ReminderDraft
    public var isCompleted: Bool
    public var isRecurring: Bool
    public var revision: String
    public init(id: String, draft: ReminderDraft, isCompleted: Bool, isRecurring: Bool, revision: String) {
        self.id = id; self.draft = draft; self.isCompleted = isCompleted
        self.isRecurring = isRecurring; self.revision = revision
    }
}

public protocol AppleReminderService: Sendable {
    func permission() async -> ReminderPermission
    func requestAccess() async throws -> ReminderPermission
    func lists() async throws -> [ReminderList]
    func reminders(listID: String) async throws -> [ReminderItem]
    func create(draft: ReminderDraft) async throws -> ReminderItem
    func setCompleted(item: ReminderItem, completed: Bool) async throws -> ReminderItem
}
