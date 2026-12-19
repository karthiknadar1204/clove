import Foundation
import Testing
@testable import MorrowCore

struct LocalStoreTests {
    @Test func roomCreateRestartEditDeleteAndDuplicateValidation() async throws {
        let fixture = try LocalFixture(); defer { fixture.cleanup() }
        let store = try await fixture.open()
        var room = try SavedRoom(name: "Design room", link: MeetingURL("https://meet.google.com/design"))
        try await store.saveRoom(room)
        let reopened = try await fixture.open()
        #expect(try await reopened.state().rooms == [room])
        let duplicate = try SavedRoom(name: "Other name", link: room.link)
        await #expect(throws: LocalDataError.duplicateRoom) { try await reopened.saveRoom(duplicate) }
        room.name = "New name"; try await reopened.saveRoom(room)
        #expect(try await store.state().rooms.first?.name == "New name")
        try await reopened.deleteRoom(id: room.id)
        #expect(try await store.state().rooms.isEmpty)
        #expect(try await store.state().snapshots.isEmpty, "Bookmarks never create remote or cached calendar items")
    }
    @Test func versionOneMigrationPreservesRoomsAndCreatesBackup() async throws {
        let fixture = try LocalFixture(); defer { fixture.cleanup() }
        try fixture.legacySQL(LocalFixture.versionOneSQL)
        let store = try await fixture.open()
        #expect(try await store.state().rooms.first?.name == "Prior room")
        let files = try FileManager.default.contentsOfDirectory(atPath: fixture.directory.path)
        #expect(files.contains { $0.hasPrefix("pre-migration-v1-") })
        var draft = MeetingDraft(); draft.title = "Retained draft"; try await store.saveMeetingDraft(draft)
        #expect(try await store.meetingDraft()?.title == "Retained draft")
    }
    @Test func failedMigrationKeepsOriginalAndBackup() async throws {
        let fixture = try LocalFixture(); defer { fixture.cleanup() }
        try fixture.legacySQL("CREATE TABLE saved_rooms(id TEXT); INSERT INTO saved_rooms VALUES('kept'); PRAGMA user_version=1;")
        let file = fixture.directory.appendingPathComponent("morrow.sqlite")
        let before = try Data(contentsOf: file)
        await #expect(throws: LocalDataError.migrationFailed) { try await fixture.open() }
        #expect(try Data(contentsOf: file) == before)
        #expect(try FileManager.default.contentsOfDirectory(atPath: fixture.directory.path).contains { $0.hasPrefix("pre-migration-v1-") })
    }
    @Test func corruptDatabaseIsNeverSilentlyReset() async throws {
        let fixture = try LocalFixture(); defer { fixture.cleanup() }
        let file = fixture.directory.appendingPathComponent("morrow.sqlite")
        let bytes = Data("not a sqlite database".utf8); try bytes.write(to: file)
        await #expect(throws: LocalDataError.corruptDatabase) { try await fixture.open() }
        #expect(try Data(contentsOf: file) == bytes)
    }
    @Test func newerDatabaseIsKeptUnchanged() async throws {
        let fixture = try LocalFixture(); defer { fixture.cleanup() }
        try fixture.legacySQL("PRAGMA user_version=99; CREATE TABLE future(value TEXT); INSERT INTO future VALUES('kept');")
        let file = fixture.directory.appendingPathComponent("morrow.sqlite"); let before = try Data(contentsOf: file)
        await #expect(throws: LocalDataError.unsupportedSchema(99)) { try await fixture.open() }
        #expect(try Data(contentsOf: file) == before)
    }
    @Test func lateSnapshotCannotOverwriteNewerRefreshOrSelection() async throws {
        let fixture = try LocalFixture(); defer { fixture.cleanup() }
        let store = try await fixture.open()
        let old = await store.beginRefresh(); let latest = await store.beginRefresh()
        let value = try LocalFixture.snapshot(events: [LocalFixture.event(title: "Latest")])
        #expect(try await store.apply(value, generation: latest))
        #expect(try await !store.apply(LocalFixture.snapshot(), generation: old))
        #expect(try await store.state().snapshots.first?.events.first?.title == "Latest")
        try await store.setSelected(sourceID: "source", calendarID: "calendar", selected: false)
        #expect(try await !store.apply(LocalFixture.snapshot(), generation: latest))
        #expect(try await store.state().visible.isEmpty)
    }
    @Test func invalidSnapshotDoesNotReplacePriorData() async throws {
        let fixture = try LocalFixture(); defer { fixture.cleanup() }
        let store = try await fixture.open(); let generation = await store.beginRefresh()
        try await store.apply(LocalFixture.snapshot(), generation: generation)
        let bad = try LocalFixture.snapshot(events: [LocalFixture.event(source: "wrong-source")])
        await #expect(throws: LocalDataError.invalidSnapshot) { try await store.apply(bad, generation: generation) }
        #expect(try await store.state().snapshots.first?.events.count == 1)
    }
    @Test func staleSourceAndOtherSourceBothSurviveRestart() async throws {
        let fixture = try LocalFixture(); defer { fixture.cleanup() }
        let store = try await fixture.open(); let generation = await store.beginRefresh()
        try await store.apply(LocalFixture.snapshot(source: "one"), generation: generation)
        try await store.apply(LocalFixture.snapshot(source: "two"), generation: generation)
        try await store.recordFailure(sourceID: "one", category: .calendarReadFailed, generation: generation)
        let reopened = try await fixture.open(); let state = try await reopened.state()
        #expect(state.snapshots.count == 2)
        #expect(state.visible.count == 2)
        #expect(state.snapshots.first(where: { $0.sourceID == "one" })?.failureCategory == RefreshFailure.calendarReadFailed.rawValue)
        #expect(state.snapshots.first(where: { $0.sourceID == "two" })?.failureCategory == nil)
        #expect(state.snapshots.first?.lastSuccess == LocalFixture.now)
    }
    @Test func hidingAndLocalLinkPersistWithoutChangingEvent() async throws {
        let fixture = try LocalFixture(); defer { fixture.cleanup() }
        let store = try await fixture.open(); let generation = await store.beginRefresh()
        let event = try LocalFixture.event(link: false)
        try await store.apply(LocalFixture.snapshot(events: [event]), generation: generation)
        let link = try MeetingURL("https://meet.google.com/local-link")
        try await store.setLocalLink(link, occurrenceID: event.id)
        try await store.setHidden([event.id], hidden: true, now: LocalFixture.now)
        let reopened = try await fixture.open()
        #expect(try await reopened.state().visible.isEmpty)
        #expect(try await reopened.state().snapshots.first?.events.first?.links.isEmpty == true)
        try await reopened.setHidden([event.id], hidden: false, now: LocalFixture.now)
        let state = try await reopened.state()
        let restored = try #require(state.visible.first)
        #expect(AgendaProjection(state: state).link(for: restored) == link)
    }
    @Test func roomDraftSurvivesRestart() async throws {
        let fixture = try LocalFixture(); defer { fixture.cleanup() }
        let store = try await fixture.open()
        var draft = RoomDraft(); draft.localID = "draft-id"; draft.name = "Unfinished bookmark"; draft.url = "https://example.com/room"; draft.hostLabel = "Fixture host"
        try await store.saveRoomDraft(draft)
        let reopened = try await fixture.open()
        #expect(try await reopened.roomDraft() == draft)
    }
    @Test func partialMigrationRollsBackEveryNewTable() async throws {
        let fixture = try LocalFixture(); defer { fixture.cleanup() }
        try fixture.legacySQL(LocalFixture.versionOneSQL + " CREATE TABLE reminder_state(conflict TEXT);")
        let file = fixture.directory.appendingPathComponent("morrow.sqlite"); let before = try Data(contentsOf: file)
        await #expect(throws: LocalDataError.migrationFailed) { try await fixture.open() }
        #expect(try Data(contentsOf: file) == before)
    }

    @Test func firstFailureIsVisibleWithoutInventingASuccessfulSnapshot() async throws {
        let fixture = try LocalFixture(); defer { fixture.cleanup() }
        let store = try await fixture.open(); let generation = await store.beginRefresh()
        try await store.recordFailure(sourceID: "new-source", category: .calendarReadFailed, generation: generation, now: LocalFixture.now)
        let state = try await store.state()
        #expect(state.snapshots.isEmpty)
        #expect(state.failures.first?.category == .calendarReadFailed)
        #expect(state.failures.first?.failedAt == LocalFixture.now)
    }

    @Test func versionTwoMigrationPreservesAnExistingDraft() async throws {
        let fixture = try LocalFixture(); defer { fixture.cleanup() }
        try fixture.legacySQL(LocalFixture.versionOneSQL + """
            CREATE TABLE drafts(id TEXT PRIMARY KEY,payload TEXT NOT NULL,updated_at REAL NOT NULL);
            CREATE TABLE sync_state(source_id TEXT PRIMARY KEY,cursor TEXT,generation INTEGER NOT NULL DEFAULT 0);
            CREATE TABLE hidden_occurrences(occurrence_id TEXT PRIMARY KEY,hidden_at REAL NOT NULL);
            CREATE TABLE reminder_state(occurrence_id TEXT PRIMARY KEY,payload TEXT NOT NULL);
            CREATE TABLE local_event_links(occurrence_id TEXT PRIMARY KEY,url TEXT NOT NULL);
            INSERT INTO drafts VALUES('room','{"name":"Prior draft","url":"https://example.com/room","hostLabel":"Fixture","destination":"System default"}',0);
            PRAGMA user_version=2;
            """)
        let store = try await fixture.open()
        #expect(try await store.roomDraft()?.name == "Prior draft")
        #expect(try await store.state().rooms.first?.name == "Prior room")
    }

}
