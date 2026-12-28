import Foundation
import EventKit
import CryptoKit
import MorrowCore

actor NativeAppleReminders: AppleReminderService {
    private let store = EKEventStore()

    func permission() -> ReminderPermission {
        switch EKEventStore.authorizationStatus(for: .reminder) {
        case .notDetermined: .notDetermined
        case .fullAccess: .granted
        case .restricted: .restricted
        default: .denied
        }
    }

    func requestAccess() async throws -> ReminderPermission {
        if try await store.requestFullAccessToReminders() {
            store.reset()
            try await EventKitAccess.waitForAuthorization(of: .reminder)
        }
        return permission()
    }

    func lists() throws -> [ReminderList] {
        try requireAccess()
        store.refreshSourcesIfNecessary()
        return store.calendars(for: .reminder).filter(\.allowsContentModifications).map {
            ReminderList(id: $0.calendarIdentifier, title: $0.title, source: $0.source.title)
        }.sorted { ($0.source, $0.title, $0.id) < ($1.source, $1.title, $1.id) }
    }

    func reminders(listID: String) async throws -> [ReminderItem] {
        try requireAccess()
        guard let calendar = store.calendar(withIdentifier: listID), calendar.allowedEntityTypes.contains(.reminder),
              calendar.allowsContentModifications else { throw SchedulingError.readOnly }
        let predicate = store.predicateForIncompleteReminders(withDueDateStarting: nil, ending: nil, calendars: [calendar])
        let values: [ReminderItem]? = await withCheckedContinuation { continuation in
            store.fetchReminders(matching: predicate) { reminders in
                continuation.resume(returning: reminders?.map(Self.value))
            }
        }
        try requireAccess()
        try Task.checkCancellation()
        guard let values else { throw SchedulingError.permission }
        return values.sorted { ($0.draft.dueDate ?? .distantFuture, $0.id) < ($1.draft.dueDate ?? .distantFuture, $1.id) }
    }

    func create(draft: ReminderDraft) throws -> ReminderItem {
        try requireAccess()
        let draft = try draft.validated()
        guard let calendar = store.calendar(withIdentifier: draft.listID), calendar.allowedEntityTypes.contains(.reminder),
              calendar.allowsContentModifications else { throw SchedulingError.readOnly }
        let reminder = EKReminder(eventStore: store)
        reminder.calendar = calendar
        reminder.title = draft.title
        reminder.notes = draft.notes
        reminder.priority = draft.priority
        if let dueDate = draft.dueDate, let zone = TimeZone(identifier: draft.timeZoneID) {
            var calendar = Calendar(identifier: .gregorian); calendar.timeZone = zone
            var components = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: dueDate)
            components.calendar = calendar; components.timeZone = zone
            reminder.dueDateComponents = components
            reminder.startDateComponents = components
        }
        if let rule = draft.recurrence {
            reminder.recurrenceRules = [try AppleRecurrence.native(rule, timeZone: TimeZone(identifier: draft.timeZoneID) ?? .current)]
        }
        try store.save(reminder, commit: true)
        return Self.value(reminder)
    }

    func setCompleted(item: ReminderItem, completed: Bool) throws -> ReminderItem {
        try requireAccess()
        store.refreshSourcesIfNecessary()
        guard let reminder = store.calendarItem(withIdentifier: item.id) as? EKReminder,
              reminder.calendar.calendarIdentifier == item.draft.listID else { throw SchedulingError.notFound }
        guard reminder.calendar.allowsContentModifications else { throw SchedulingError.readOnly }
        let current = Self.value(reminder)
        if current.isCompleted == completed { return current }
        guard current.revision == item.revision else { throw SchedulingError.changed }
        guard completed || !current.isRecurring else { throw SchedulingError.unsupported }
        reminder.isCompleted = completed
        try store.save(reminder, commit: true)
        return Self.value(reminder)
    }

    private func requireAccess() throws {
        guard permission() == .granted else { throw SchedulingError.permission }
    }

    nonisolated private static func value(_ reminder: EKReminder) -> ReminderItem {
        let components = reminder.dueDateComponents
        let zone = components?.timeZone ?? reminder.timeZone ?? .current
        var calendar = Calendar(identifier: .gregorian); calendar.timeZone = zone
        let draft = ReminderDraft(listID: reminder.calendar.calendarIdentifier, title: reminder.title ?? "Untitled reminder",
            notes: reminder.notes ?? "", dueDate: components.flatMap { calendar.date(from: $0) }, timeZoneID: zone.identifier,
            priority: reminder.priority, recurrence: AppleRecurrence.value(reminder.recurrenceRules, timeZone: zone, anchor: components.flatMap { calendar.date(from: $0) }))
        let encoder = JSONEncoder(); encoder.outputFormatting = .sortedKeys
        let data = (try? encoder.encode(draft)) ?? Data()
        let metadata = [String(describing: reminder.lastModifiedDate), String(reminder.isCompleted),
                        String(describing: reminder.completionDate), String(describing: components)] + AppleRecurrence.fingerprint(reminder.recurrenceRules)
        let revision = SHA256.hash(data: data + Data(metadata.joined(separator: "\n").utf8)).map { String(format: "%02x", $0) }.joined()
        return ReminderItem(id: reminder.calendarItemIdentifier, draft: draft, isCompleted: reminder.isCompleted,
                            isRecurring: reminder.hasRecurrenceRules, revision: revision)
    }
}
