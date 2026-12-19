import Foundation
import CSQLite
import Testing
@testable import MorrowCore

struct LocalFixture {
    let directory: URL
    static let now = Date(timeIntervalSince1970: 1_795_000_000)
    init() throws {
        var root = URL(fileURLWithPath: #filePath)
        for _ in 0..<5 { root.deleteLastPathComponent() }
        directory = root.appendingPathComponent("build/phase02-test-data/" + UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }
    func cleanup() { try? FileManager.default.removeItem(at: directory) }
    func open() async throws -> LocalStore { try await LocalStore.open(directory: directory) }
    static func event(id: String = "event", source: String = "source", start: Date = now, title: String = "Fixture event", canEdit: Bool = false, link: Bool = true) throws -> CalendarOccurrence {
        CalendarOccurrence(identity: OccurrenceIdentity(sourceID: source, accountID: source, calendarID: "calendar", providerEventID: id, originalStart: start), title: title,
                           span: .timed(start: start, end: start.addingTimeInterval(1800), timeZoneID: "UTC"), links: link ? [try MeetingURL("https://meet.google.com/fixture-test-call")] : [], canEdit: canEdit)
    }
    static func snapshot(source: String = "source", events: [CalendarOccurrence]? = nil) throws -> SourceSnapshot {
        SourceSnapshot(sourceID: source, sourceName: "Fixture source", accountID: source,
                       calendars: [SourceCalendar(id: "calendar", sourceID: source, accountID: source, name: "Fixture calendar", sourceName: "Fixture source", allowsModifications: true)],
                       events: try events ?? [event(source: source)], windows: [LoadedWindow(start: now.addingTimeInterval(-86400), end: now.addingTimeInterval(86400))], lastSuccess: now)
    }
    func legacySQL(_ sql: String) throws {
        var db: OpaquePointer?
        try #require(sqlite3_open(directory.appendingPathComponent("morrow.sqlite").path, &db) == SQLITE_OK)
        defer { sqlite3_close(db) }
        try #require(sqlite3_exec(db, sql, nil, nil, nil) == SQLITE_OK)
    }
    static let versionOneSQL = """
        CREATE TABLE sources(id TEXT PRIMARY KEY, name TEXT NOT NULL, account_id TEXT NOT NULL);
        CREATE TABLE selected_calendars(source_id TEXT NOT NULL, calendar_id TEXT NOT NULL, selected INTEGER NOT NULL, PRIMARY KEY(source_id,calendar_id));
        CREATE TABLE event_snapshots(source_id TEXT PRIMARY KEY, payload TEXT NOT NULL, last_success REAL NOT NULL, failure_category TEXT);
        CREATE TABLE saved_rooms(id TEXT PRIMARY KEY, url TEXT NOT NULL UNIQUE, payload TEXT NOT NULL);
        PRAGMA user_version=1;
        INSERT INTO saved_rooms VALUES('legacy','https://meet.google.com/legacy','{"id":"legacy","name":"Prior room","link":"https://meet.google.com/legacy","hostLabel":"","destination":"System default"}');
        """
}
