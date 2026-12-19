import MorrowCore

extension AttentionWorkspace {
    func reminder(for event: CanonicalOccurrence) -> EventReminder? {
        session?.scheduling?.reminderIndex.reminder(for: event.records)
    }
}

extension EventReminderIndex {
    mutating func apply(_ intent: AppleSchedulingIntent) {
        guard intent.state == .succeeded, let result = intent.result else { return }
        let singleInstance = intent.original?.occurrence.isRecurring == true
        for identity in Set([result.occurrence.identity, result.providerIdentity]) {
            applyNative(identity: identity, singleInstance: singleInstance,
                        rule: intent.draft.localReminder, deleted: intent.kind == "delete")
        }
    }

    func reminder(for details: AppleEventDetails) -> EventReminder? {
        let item = details.occurrence
        let physical = CalendarOccurrence(identity: details.providerIdentity, title: item.title, span: item.span, isRecurring: item.isRecurring)
        return reminder(for: [physical, item])
    }
}
