import Foundation
import CSQLite
import Darwin

final class SQLiteDatabase {
    private var handle: OpaquePointer?
    static let schemaVersion = 6

    init(path requestedPath: URL) throws {
        let path = try Self.prepareStorage(at: requestedPath)
        let flags = SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE | SQLITE_OPEN_FULLMUTEX | SQLITE_OPEN_NOFOLLOW
        guard sqlite3_open_v2(path.path, &handle, flags, nil) == SQLITE_OK else { sqlite3_close(handle); handle = nil; throw LocalDataError.storageUnavailable }
        var initialized = false
        defer { if !initialized { sqlite3_close(handle); handle = nil } }
        try Self.restrictAccess(to: path, type: .typeRegular, permissions: 0o600)
        sqlite3_busy_timeout(handle, 3000)
        guard try query("PRAGMA quick_check").first?.values.first?.string == "ok" else { throw LocalDataError.corruptDatabase }
        let version = Int(try query("PRAGMA user_version").first?.values.first?.integer ?? 0)
        guard version <= Self.schemaVersion else { throw LocalDataError.unsupportedSchema(version) }
        if version > 0 && version < Self.schemaVersion {
            try backup(to: path.deletingLastPathComponent().appendingPathComponent("pre-migration-v\(version)-\(UUID().uuidString).sqlite"))
        }
        if version < Self.schemaVersion {
            do {
                try transaction {
                    if version == 0 { try execute(Self.versionOne) }
                    else {
                        let names = Set(try query("SELECT name FROM sqlite_master WHERE type='table'").compactMap { $0["name"]?.string })
                        guard Set(["sources", "selected_calendars", "event_snapshots", "saved_rooms"]).isSubset(of: names) else { throw LocalDataError.migrationFailed }
                    }
                    if version < 2 { try execute(Self.versionTwo) }
                    if version < 3 { try execute(Self.versionThree) }
                    if version < 4 {
                        try execute("CREATE TABLE provider_connections(id TEXT PRIMARY KEY, subject TEXT NOT NULL UNIQUE, revision TEXT NOT NULL, payload TEXT NOT NULL)")
                        try execute("CREATE TABLE credential_cleanup(reference TEXT PRIMARY KEY)")
                    }
                    if version < 5 {
                        try execute("CREATE TABLE meeting_settings(id TEXT PRIMARY KEY, payload TEXT NOT NULL)")
                        try execute("CREATE TABLE chosen_links(occurrence_id TEXT PRIMARY KEY, url TEXT NOT NULL)")
                    }
                    if version < 6 {
                        try execute("CREATE TABLE google_calendar_cache(source_id TEXT PRIMARY KEY, revision TEXT NOT NULL, payload TEXT NOT NULL)")
                        try execute("CREATE TABLE google_operations(id TEXT PRIMARY KEY, connection_id TEXT NOT NULL, payload TEXT NOT NULL)")
                        try execute("CREATE TABLE google_associations(id TEXT PRIMARY KEY, payload TEXT NOT NULL)")
                    }
                    try execute("PRAGMA user_version=6")
                }
            } catch { throw LocalDataError.migrationFailed }
        }
        try execute("PRAGMA foreign_keys=ON")
        try execute("PRAGMA journal_mode=WAL")
        try execute("PRAGMA synchronous=FULL")
        initialized = true
    }

    deinit { sqlite3_close(handle) }

    private static func prepareStorage(at path: URL) throws -> URL {
        let directory = path.deletingLastPathComponent()
        let files = FileManager.default
        try files.createDirectory(at: directory, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        try restrictAccess(to: directory, type: .typeDirectory, permissions: 0o700)
        let sidecars = Set(["-wal", "-shm", "-journal"].map { path.lastPathComponent + $0 })
        for name in try files.contentsOfDirectory(atPath: directory.path) where sidecars.contains(name) {
            try restrictAccess(to: directory.appendingPathComponent(name), type: .typeRegular, permissions: 0o600)
        }
        guard let canonicalDirectory = realpath(directory.path, nil) else { throw LocalDataError.storageUnavailable }
        defer { free(canonicalDirectory) }
        return URL(fileURLWithPath: String(cString: canonicalDirectory), isDirectory: true).appendingPathComponent(path.lastPathComponent)
    }

    private static func restrictAccess(to url: URL, type: FileAttributeType, permissions: Int) throws {
        let files = FileManager.default
        let attributes = try files.attributesOfItem(atPath: url.path)
        guard attributes[.type] as? FileAttributeType == type,
              type == .typeDirectory || attributes[.referenceCount] as? Int == 1 else { throw LocalDataError.storageUnavailable }
        if attributes[.posixPermissions] as? Int != permissions {
            try files.setAttributes([.posixPermissions: permissions], ofItemAtPath: url.path)
        }
    }

    func execute(_ sql: String, _ values: [SQLiteValue] = []) throws {
        if values.isEmpty {
            guard sqlite3_exec(handle, sql, nil, nil, nil) == SQLITE_OK else { throw error() }
            return
        }
        let statement = try prepare(sql, values)
        defer { sqlite3_finalize(statement) }
        guard sqlite3_step(statement) == SQLITE_DONE else { throw error() }
    }

    func query(_ sql: String, _ values: [SQLiteValue] = []) throws -> [[String: SQLiteValue]] {
        let statement = try prepare(sql, values)
        defer { sqlite3_finalize(statement) }
        var rows: [[String: SQLiteValue]] = []
        var result = sqlite3_step(statement)
        while result == SQLITE_ROW {
            var row: [String: SQLiteValue] = [:]
            for index in 0..<sqlite3_column_count(statement) {
                let key = String(cString: sqlite3_column_name(statement, index))
                switch sqlite3_column_type(statement, index) {
                case SQLITE_INTEGER: row[key] = .integer(sqlite3_column_int64(statement, index))
                case SQLITE_FLOAT: row[key] = .number(sqlite3_column_double(statement, index))
                case SQLITE_TEXT:
                    if let value = sqlite3_column_text(statement, index) { row[key] = .text(String(cString: value)) }
                default: row[key] = .null
                }
            }
            rows.append(row); result = sqlite3_step(statement)
        }
        guard result == SQLITE_DONE else { throw error() }
        return rows
    }

    func transaction(_ operation: () throws -> Void) throws {
        try execute("BEGIN IMMEDIATE")
        do { try operation(); try execute("COMMIT") }
        catch { try? execute("ROLLBACK"); throw error }
    }

    private func prepare(_ sql: String, _ values: [SQLiteValue]) throws -> OpaquePointer {
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(handle, sql, -1, &statement, nil) == SQLITE_OK, let statement else { throw error() }
        for (offset, value) in values.enumerated() {
            let index = Int32(offset + 1)
            let result: Int32
            switch value {
            case .text(let text): result = text.withCString { sqlite3_bind_text(statement, index, $0, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self)) }
            case .integer(let number): result = sqlite3_bind_int64(statement, index, number)
            case .number(let number): result = sqlite3_bind_double(statement, index, number)
            case .null: result = sqlite3_bind_null(statement, index)
            }
            guard result == SQLITE_OK else { sqlite3_finalize(statement); throw error() }
        }
        return statement
    }

    private func error() -> LocalDataError {
        switch sqlite3_errcode(handle) {
        case SQLITE_CORRUPT, SQLITE_NOTADB: .corruptDatabase
        default: .storageUnavailable
        }
    }

    private func backup(to url: URL) throws {
        var destination: OpaquePointer?
        guard sqlite3_open_v2(url.path, &destination, SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE | SQLITE_OPEN_NOFOLLOW, nil) == SQLITE_OK else { sqlite3_close(destination); throw LocalDataError.migrationFailed }
        defer { sqlite3_close(destination) }
        try Self.restrictAccess(to: url, type: .typeRegular, permissions: 0o600)
        guard let backup = sqlite3_backup_init(destination, "main", handle, "main") else { throw LocalDataError.migrationFailed }
        let step = sqlite3_backup_step(backup, -1)
        let finish = sqlite3_backup_finish(backup)
        guard step == SQLITE_DONE, finish == SQLITE_OK else { throw LocalDataError.migrationFailed }
    }

    private static let versionOne = """
        CREATE TABLE sources(id TEXT PRIMARY KEY, name TEXT NOT NULL, account_id TEXT NOT NULL);
        CREATE TABLE selected_calendars(source_id TEXT NOT NULL, calendar_id TEXT NOT NULL, selected INTEGER NOT NULL, PRIMARY KEY(source_id,calendar_id));
        CREATE TABLE event_snapshots(source_id TEXT PRIMARY KEY, payload TEXT NOT NULL, last_success REAL NOT NULL, failure_category TEXT);
        CREATE TABLE saved_rooms(id TEXT PRIMARY KEY, url TEXT NOT NULL UNIQUE, payload TEXT NOT NULL);
        """
    private static let versionTwo = """
        CREATE TABLE drafts(id TEXT PRIMARY KEY, payload TEXT NOT NULL, updated_at REAL NOT NULL);
        CREATE TABLE sync_state(source_id TEXT PRIMARY KEY, cursor TEXT, generation INTEGER NOT NULL DEFAULT 0);
        CREATE TABLE hidden_occurrences(occurrence_id TEXT PRIMARY KEY, hidden_at REAL NOT NULL);
        CREATE TABLE reminder_state(occurrence_id TEXT PRIMARY KEY, payload TEXT NOT NULL);
        CREATE TABLE local_event_links(occurrence_id TEXT PRIMARY KEY, url TEXT NOT NULL);
        """
    private static let versionThree = """
        CREATE TABLE source_failures(source_id TEXT PRIMARY KEY, category TEXT NOT NULL, failed_at REAL NOT NULL);
        INSERT INTO source_failures SELECT source_id,failure_category,last_success FROM event_snapshots WHERE failure_category IS NOT NULL;
        """

}
