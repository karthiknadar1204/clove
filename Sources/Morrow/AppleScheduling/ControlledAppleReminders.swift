#if DEBUG
import EventKit
import Foundation
import MorrowCore

actor ControlledAppleReminders: AppleReminderService {
    private var access: ReminderPermission = .notDetermined
    private var values: [String: ReminderItem] = [:]
    private let deny = ProcessInfo.processInfo.arguments.contains("--reminders-denied")
    private let fail = ProcessInfo.processInfo.arguments.contains("--reminders-write-denied")

    func permission() -> ReminderPermission { access }
    func requestAccess() -> ReminderPermission { access = deny ? .denied : .granted; return access }
    func lists() throws -> [ReminderList] {
        guard access == .granted else { throw SchedulingError.permission }
        return [ReminderList(id: "test-reminders", title: "TEST Reminders", source: "Controlled fixture")]
    }
    func reminders(listID: String) throws -> [ReminderItem] {
        guard access == .granted else { throw SchedulingError.permission }
        return values.values.filter { $0.draft.listID == listID && !$0.isCompleted }.sorted { $0.id < $1.id }
    }
    func create(draft: ReminderDraft) throws -> ReminderItem {
        if ProcessInfo.processInfo.arguments.contains("--reminders-revoked-on-save") { access = .denied }
        guard access == .granted else { throw SchedulingError.permission }
        guard !fail else { throw SchedulingError.readOnly }
        let draft = try draft.validated()
        guard draft.listID == "test-reminders" else { throw SchedulingError.notFound }
        let id = UUID().uuidString
        let value = ReminderItem(id: id, draft: draft, isCompleted: false, isRecurring: draft.recurrence != nil, revision: "1")
        values[id] = value
        return value
    }
    func setCompleted(item: ReminderItem, completed: Bool) throws -> ReminderItem {
        guard access == .granted else { throw SchedulingError.permission }
        guard var current = values[item.id] else { throw SchedulingError.notFound }
        if current.isCompleted == completed { return current }
        guard current.revision == item.revision else { throw SchedulingError.changed }
        guard completed || !current.isRecurring else { throw SchedulingError.unsupported }
        current.isCompleted = completed
        current.revision = UUID().uuidString
        values[item.id] = current
        if completed, ProcessInfo.processInfo.arguments.contains("--reminders-revoked-after-completion") {
            access = .denied
            NotificationCenter.default.post(name: .EKEventStoreChanged, object: nil)
        }
        return current
    }
}
#endif
