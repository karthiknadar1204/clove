import Foundation
import Testing
@testable import MorrowCore

struct ReminderDraftTests {
    @Test func reminderPreservesSupportedFieldsAndStableIdentity() throws {
        let due = Date(timeIntervalSince1970: 1_802_000_000)
        let draft = ReminderDraft(listID: "native-list", title: "  Prepare review  ", notes: "Bring the sketches",
                                  dueDate: due, timeZoneID: "America/New_York", priority: 1,
                                  recurrence: RecurrenceRule(frequency: .weekly, end: .count(4)))
        let valid = try draft.validated()
        #expect(valid.title == "Prepare review")
        #expect(valid.notes == "Bring the sketches")
        #expect(valid.dueDate == due)
        #expect(valid.priority == 1)
        #expect(valid.timeZoneID == "America/New_York")
        let saved = ReminderItem(id: "native-reminder-identity", draft: valid, isCompleted: false, isRecurring: true, revision: "v1")
        let reopened = try JSONDecoder().decode(ReminderItem.self, from: JSONEncoder().encode(saved))
        #expect(reopened == saved)
        #expect(reopened.id == "native-reminder-identity")
    }

    @Test(arguments: ["", "  \n "])
    func missingTitleRejectsSave(_ title: String) {
        #expect(throws: SchedulingError.invalidDraft) { try ReminderDraft(listID: "list", title: title).validated() }
    }

    @Test func reminderRequiresWritableDestinationAndKnownTimeZone() {
        #expect(throws: SchedulingError.invalidDraft) { try ReminderDraft(title: "Plan").validated() }
        #expect(throws: SchedulingError.invalidDraft) {
            try ReminderDraft(listID: "list", title: "Plan", timeZoneID: "Fake/Zone").validated()
        }
    }

    @Test(arguments: [2, 4, 10, -1])
    func unsupportedPriorityRejectsSave(_ priority: Int) {
        #expect(throws: SchedulingError.invalidDraft) { try ReminderDraft(listID: "list", title: "Plan", priority: priority).validated() }
    }

    @Test func repeatingReminderNeedsDueDateAndFutureEnd() throws {
        let repeatRule = RecurrenceRule(frequency: .daily, end: .count(4))
        #expect(throws: SchedulingError.invalidDraft) {
            try ReminderDraft(listID: "list", title: "Plan", recurrence: repeatRule).validated()
        }
        let past = try LocalDay(year: 2020, month: 1, day: 1)
        #expect(throws: SchedulingError.invalidRecurrence) {
            try ReminderDraft(listID: "list", title: "Plan", dueDate: Date(timeIntervalSince1970: 1_802_000_000),
                              recurrence: RecurrenceRule(frequency: .weekly, end: .until(past))).validated()
        }
    }

    @Test func relaunchRetainsDraftAndUncertainCreateUntilChecked() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("clove-reminder-persistence-" + UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let due = Date(timeIntervalSince1970: 1_802_000_000)
        let draft = ReminderDraft(listID: "test-list", title: "TEST Retained reminder", notes: "Keep my notes", dueDate: due,
                                  timeZoneID: "Europe/London", priority: 5)
        let original = try await LocalStore.open(directory: directory)
        let workspace = ReminderWorkspaceDraft(draft: draft, dueDateFallback: due)
        let attempt = ReminderCreateRecord(operationID: "same-operation-after-restart", draft: draft)
        try await original.saveReminderWorkspaceDraft(workspace)
        try await original.saveReminderCreateRecord(attempt)
        let reopened = try await LocalStore.open(directory: directory)
        #expect(try await reopened.reminderWorkspaceDraft() == workspace)
        #expect(try await reopened.reminderCreateRecord() == attempt)
        let saved = ReminderItem(id: "confirmed-native-id", draft: draft, isCompleted: false, isRecurring: false, revision: "v1")
        var receipt = attempt; receipt.result = saved
        try await reopened.saveReminderCreateRecord(receipt)
        #expect(try await original.reminderCreateRecord()?.result?.id == "confirmed-native-id")
        try await reopened.clearReminderCreateRecord()
        #expect(try await original.reminderCreateRecord() == nil)
        #expect(try await reopened.reminderWorkspaceDraft() == workspace)
    }
}
