import Foundation
import Testing
@testable import MorrowCore

@Suite("Scheduling operation restart recovery")
struct SchedulingOperationRecoveryTests {
    @Test(arguments: [GoogleCreationOperation.Kind.delete, .edit, .conferenceRepair])
    func unfinishedJournalWinsOverAnOlderEditorReceipt(kind: GoogleCreationOperation.Kind) async throws {
        let fixture = try await GoogleFixture.make()
        defer { fixture.local.cleanup() }
        let draft = GoogleEventDraft(connectionID: fixture.connection.id, calendarID: "primary", title: "Reviewed event",
            start: .now, end: Date().addingTimeInterval(1800), timeZoneID: "UTC",
            scheduling: GoogleScheduleFields(span: .timed(start: .now, end: Date().addingTimeInterval(1800), timeZoneID: "UTC")))
        var previous = GoogleCreationOperation(connection: fixture.connection, kind: .event, draft: draft)
        previous.state = .succeeded
        let pending = GoogleCreationOperation(connection: fixture.connection, kind: kind, draft: draft, editing: try schedulingRecord())
        try await fixture.store.saveGoogleOperation(previous)
        try await fixture.store.saveGoogleOperation(pending)
        let journal = try await fixture.store.googleOperations()
        #expect(SchedulingOperationRecovery.select(from: journal, storedID: previous.id)?.id == pending.id)
        #expect(SchedulingOperationRecovery.select(from: journal, storedID: nil)?.id == pending.id)
    }

    @Test func completedJournalKeepsTheStoredEditorOperation() async throws {
        let fixture = try await GoogleFixture.make()
        defer { fixture.local.cleanup() }
        let span = EventSpan.timed(start: .now, end: Date().addingTimeInterval(1800), timeZoneID: "UTC")
        let draft = GoogleEventDraft(connectionID: fixture.connection.id, calendarID: "primary", title: "Saved event",
            start: span.start!, end: span.end!, timeZoneID: "UTC", scheduling: GoogleScheduleFields(span: span))
        var saved = GoogleCreationOperation(connection: fixture.connection, kind: .event, draft: draft)
        saved.state = .succeeded
        #expect(SchedulingOperationRecovery.select(from: [saved], storedID: saved.id)?.id == saved.id)
        #expect(SchedulingOperationRecovery.select(from: [saved], storedID: nil) == nil)
    }

    @Test func recoveredEventCannotRetargetAnUnrelatedDraft() async throws {
        let fixture = try await GoogleFixture.make()
        defer { fixture.local.cleanup() }
        let span = EventSpan.timed(start: .now, end: Date().addingTimeInterval(1800), timeZoneID: "UTC")
        let draft = GoogleEventDraft(connectionID: fixture.connection.id, calendarID: "primary", title: "Event A",
            start: span.start!, end: span.end!, timeZoneID: "UTC", scheduling: GoogleScheduleFields(span: span))
        let destination = SchedulingDestination.google(connectionID: fixture.connection.id, calendarID: "primary")
        let operation = GoogleCreationOperation(connection: fixture.connection, kind: .edit, draft: draft, editing: try schedulingRecord(id: "event-a"))
        var unrelated = draft; unrelated.title = "Unsent draft B"
        #expect(SchedulingOperationRecovery.belongsToEditor(operation, destination: destination, draft: unrelated, targetID: nil) == false)
        #expect(SchedulingOperationRecovery.belongsToEditor(operation, destination: destination, draft: unrelated, targetID: "event-b") == false)
        #expect(SchedulingOperationRecovery.belongsToEditor(operation, destination: .google(connectionID: fixture.connection.id, calendarID: "other"), draft: draft, targetID: "event-a") == false)
        #expect(SchedulingOperationRecovery.belongsToEditor(operation, destination: destination, draft: nil, targetID: "event-a"))
    }
}
