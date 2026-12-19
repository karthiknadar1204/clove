import Foundation
import Testing
@testable import MorrowCore

@Suite("Attention local persistence")
struct AttentionStoreTests {
    @Test func preferencesAndClaimsSurviveDatabaseReopen() async throws {
        let fixture = try LocalFixture()
        defer { fixture.cleanup() }
        let store = try await fixture.open()
        #expect(try await store.attentionState() == AttentionPersistentState())
        var state = AttentionPersistentState()
        state.preferences.systemEnabled = true
        state.preferences.autoOpenCalendars = ["fixture-calendar"]
        let start = LocalFixture.now.addingTimeInterval(600)
        let event = AttentionEvent(id: "current", aliases: ["stable"], calendarKeys: ["fixture-calendar"],
                                   title: "Do not persist this title", calendarLabel: "Private", start: start,
                                   end: start.addingTimeInterval(1800), meetURL: try MeetingURL("https://meet.google.com/abc-defg-hij"), fresh: true)
        let plan = try state.journal.reconcile(events: [event], preferences: state.preferences, now: LocalFixture.now,
                                               licensed: true, notificationsAllowed: true)
        let notice = try #require(plan.notifications.first)
        let claimed = state.journal.claim(notice, now: LocalFixture.now)
        #expect(claimed)
        try await store.saveAttentionState(state)
        let reopened = try await fixture.open()
        var loaded = try await reopened.attentionState()
        #expect(loaded == state)
        let result = try loaded.journal.reconcile(events: [event], preferences: loaded.preferences,
                                                 now: notice.fireDate.addingTimeInterval(1), licensed: true, notificationsAllowed: true)
        #expect(result.notifications.isEmpty)
        #expect(result.retainedNotificationIDs == [notice.id])
    }

    @Test func invalidSettingsDoNotOverwriteGoodState() async throws {
        let fixture = try LocalFixture()
        defer { fixture.cleanup() }
        let store = try await fixture.open()
        var good = AttentionPersistentState()
        good.preferences.systemEnabled = true
        try await store.saveAttentionState(good)
        var bad = good; bad.preferences.leadMinutes = 999
        await #expect(throws: AttentionError.invalidPreferences) { try await store.saveAttentionState(bad) }
        #expect(try await store.attentionState() == good)
    }

    @Test func corruptJournalFailsClosed() async throws {
        let fixture = try LocalFixture()
        defer { fixture.cleanup() }
        let store = try await fixture.open()
        try fixture.legacySQL("INSERT INTO reminder_state(occurrence_id,payload) VALUES('phase09-v1','{}')")
        await #expect(throws: LocalDataError.corruptPayload) { try await store.attentionState() }
    }

    @Test func unrelatedReminderStateIsPreserved() async throws {
        let fixture = try LocalFixture()
        defer { fixture.cleanup() }
        let store = try await fixture.open()
        try fixture.legacySQL("INSERT INTO reminder_state(occurrence_id,payload) VALUES('another-feature','keep-this')")
        try await store.saveAttentionState(.init())
        try fixture.legacySQL("CREATE TEMP TABLE preserved AS SELECT CASE WHEN payload='keep-this' THEN 1 ELSE NULL END AS present FROM reminder_state WHERE occurrence_id='another-feature'; CREATE TEMP TABLE assertion(value INTEGER NOT NULL); INSERT INTO assertion SELECT present FROM preserved;")
        #expect(try await store.attentionState() == AttentionPersistentState())
    }
}
