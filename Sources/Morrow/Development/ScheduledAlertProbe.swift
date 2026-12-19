#if DEBUG
import Foundation
import MorrowCore

@MainActor
enum ScheduledAlertProbe {
    static func run(session: ShellSession, to output: URL) async {
        guard session.isControlledTest, let editor = session.scheduling, let sync = session.google,
              let alerts = session.attention, let client = alerts.notifications as? ControlledMeetingNotificationClient,
              let store = session.local?.store else { return }
        var checks: [String: Bool] = [:]
        var route: ScreenID?
        editor.onRequest = { route = $0 }
        let title = "TEST Scheduled alert"
        func queued() -> [NativeMeetingNotice] { client.scheduled.values.filter { $0.title == title } }
        func refresh() async throws {
            let deadline = ContinuousClock.now.advanced(by: .seconds(5))
            while sync.syncing {
                guard ContinuousClock.now < deadline else { throw ProviderError.timedOut }
                try await Task.sleep(for: .milliseconds(20))
            }
            await sync.refreshAndWait()
            await alerts.waitForIdle()
        }
        func save() async throws {
            editor.inputsChanged()
            editor.review()
            try await editor.flush()
            if route == .conflict { editor.acceptConflicts() }
            guard route == .review else { throw SchedulingError.invalidDraft }
            editor.save()
            try await editor.flush()
            guard route == .saved else { throw SchedulingError.storage }
            try await refresh()
        }
        do {
            guard try await store.googleOperations().isEmpty else { throw SchedulingError.storage }
            await alerts.setSystemEnabled(true)
            editor.startNew()
            editor.title = title
            editor.date = Date().addingTimeInterval(2 * 86400)
            editor.clock = "23:45"
            editor.timedReminder = .minutesBefore(15)
            try await save()
            checks["separate_calendar_drafts"] = try await store.googleDraft() == nil
            guard let receipt = editor.receipt, let start = receipt.span.start else { throw SchedulingError.storage }
            checks["overnight_date"] = receipt.span.end == start.addingTimeInterval(1800)
            checks["timed_queue"] = queued().count == 1 && queued().first?.fireDate == start.addingTimeInterval(-900)
            editor.reopenSaved()
            try await editor.flush()
            checks["reopen_timed"] = editor.isEditing && editor.timedReminder == .minutesBefore(15)
            editor.allDay = true
            editor.reminderDaysBefore = 1
            editor.reminderClock = "08:45"
            try await save()
            guard let saved = editor.receipt, case .allDay(let first, let last, let zone) = saved.span,
                  let previous = first.adding(days: -1),
                  case .valid(let due) = ZonedDateResolver.resolve(day: previous, hour: 8, minute: 45, timeZoneID: zone) else {
                throw SchedulingError.invalidTime
            }
            checks["same_event_inclusive_range"] = saved.eventID == receipt.eventID && first.adding(days: 2) == last
            checks["day_replaces_timed_queue"] = queued().count == 1 && queued().first?.fireDate == due && queued().first?.showsJoinButton == false
            checks["no_day_auto_open"] = alerts.events.contains { $0.title == title && $0.isAllDay && $0.meetURL == nil }
            await editor.start()
            try await refresh()
            checks["restored_from_journal"] = queued().count == 1 && queued().first?.fireDate == due
            editor.reopenSaved()
            try await editor.flush()
            checks["reopen_day"] = editor.allDay && editor.reminderClock == "08:45" && editor.reminderDaysBefore == 1
            editor.prepareDelete()
            editor.confirmDelete()
            try await editor.flush()
            try await refresh()
            checks["delete_clears_queue"] = editor.receipt?.isCanceled == true && queued().isEmpty && !alerts.events.contains { $0.title == title }
            checks["apple_timed_receipt"] = try await restoreAppleReceipt(editor, store: store, allDay: false)
            checks["apple_all_day_receipt"] = try await restoreAppleReceipt(editor, store: store, allDay: true)
        } catch { checks["lifecycle_completed"] = false }
        let result: [String: Any] = ["passed": checks.values.allSatisfy { $0 }, "checks": checks]
        try? JSONSerialization.data(withJSONObject: result, options: [.prettyPrinted, .sortedKeys]).write(to: output, options: .atomic)
    }

    private static func restoreAppleReceipt(_ editor: SchedulingWorkspace, store: LocalStore, allDay: Bool) async throws -> Bool {
        let start = Date.now.addingTimeInterval(3 * 86400)
        let day = LocalDay(containing: start, in: .current)
        guard let tomorrow = day.adding(days: 1) else { throw SchedulingError.invalidTime }
        let zone = TimeZone.current.identifier
        let span: EventSpan = allDay
            ? .allDay(start: day, exclusiveEnd: tomorrow, timeZoneID: zone)
            : .timed(start: start, end: start.addingTimeInterval(1800), timeZoneID: zone)
        let id = UUID().uuidString
        let identity = OccurrenceIdentity(sourceID: "apple", accountID: "apple", calendarID: "local",
                                          providerEventID: id, originalStart: start)
        let event = CalendarOccurrence(identity: identity, title: "TEST Apple reminder", span: span, isRecurring: false)
        var draft = SchedulingDraft(destination: .eventKit(calendarID: "local"), title: event.title, span: span, conference: .none)
        let saved = AppleEventDetails(occurrence: event, draft: draft, revision: "1", supportedScopes: [.occurrence],
                                      nativeEventIdentifier: id, recurrenceEditable: false, existingGuestCount: 0)
        draft.localReminder = allDay ? .day(daysBefore: 1, hour: 16, minute: 10) : .minutesBefore(17)
        let intent = AppleSchedulingIntent(id: id, kind: "create", state: .succeeded, draft: draft,
                                           original: nil, result: saved, createdAt: .now)
        let state = SchedulingStoredState(form: SchedulingForm(), editScope: .occurrence, applePendingOperationID: id)
        try await store.saveAppleSchedulingOperation(id: id, payload: JSONEncoder().encode(intent))
        try await store.saveSchedulingPayload(JSONEncoder().encode(state))
        await editor.start()
        guard editor.receipt?.eventID == id, editor.receipt?.localReminder == draft.localReminder,
              editor.reminderIndex.reminder(for: saved) == draft.localReminder, !editor.hasSavedDraft else { return false }
        editor.begin(on: tomorrow)
        try await editor.flush()
        return !editor.isEditing && editor.title.isEmpty && !editor.needsDraftChoice
    }
}
#endif
