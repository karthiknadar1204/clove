import Foundation

public actor LocalStore {
    let database: SQLiteDatabase
    private var generation: UInt64 = 0
    public let directory: URL

    private init(directory: URL) throws {
        self.directory = directory
        database = try SQLiteDatabase(path: directory.appendingPathComponent("morrow.sqlite"))
    }

    @concurrent public static func open(directory: URL) async throws -> LocalStore { try LocalStore(directory: directory) }

    public func beginRefresh() -> UInt64 { generation &+= 1; return generation }

    @discardableResult
    public func apply(_ snapshot: SourceSnapshot, generation requested: UInt64) throws -> Bool {
        try Task.checkCancellation()
        guard requested == generation else { return false }
        let calendarIDs = Set(snapshot.calendars.map(\.id))
        guard !snapshot.sourceID.isEmpty, !snapshot.accountID.isEmpty, !snapshot.windows.isEmpty, snapshot.windows.count <= 2,
              snapshot.windows.reduce(0, { $0 + $1.end.timeIntervalSince($1.start) }) <= 94 * 86400,
              snapshot.windows.allSatisfy({ $0.end > $0.start && $0.end.timeIntervalSince($0.start) <= 93 * 86400 }),
              calendarIDs.count == snapshot.calendars.count,
              snapshot.calendars.allSatisfy({ $0.sourceID == snapshot.sourceID && $0.accountID == snapshot.accountID }),
              snapshot.events.allSatisfy({ $0.identity.sourceID == snapshot.sourceID && $0.identity.accountID == snapshot.accountID && calendarIDs.contains($0.identity.calendarID) && !$0.identity.providerEventID.isEmpty && $0.span.valid }) else { throw LocalDataError.invalidSnapshot }
        var clean = snapshot; clean.failureCategory = nil
        let payload = try encode(clean)
        try database.transaction {
            try database.execute("INSERT INTO sources(id,name,account_id) VALUES(?,?,?) ON CONFLICT(id) DO UPDATE SET name=excluded.name,account_id=excluded.account_id", [.text(snapshot.sourceID), .text(snapshot.sourceName), .text(snapshot.accountID)])
            for calendar in snapshot.calendars {
                try database.execute("INSERT OR IGNORE INTO selected_calendars(source_id,calendar_id,selected) VALUES(?,?,?)", [.text(snapshot.sourceID), .text(calendar.id), .integer(calendar.isSelected ? 1 : 0)])
            }
            try database.execute("INSERT INTO event_snapshots(source_id,payload,last_success,failure_category) VALUES(?,?,?,NULL) ON CONFLICT(source_id) DO UPDATE SET payload=excluded.payload,last_success=excluded.last_success,failure_category=NULL", [.text(snapshot.sourceID), .text(payload), .number(snapshot.lastSuccess.timeIntervalSince1970)])
            try database.execute("DELETE FROM source_failures WHERE source_id=?", [.text(snapshot.sourceID)])
            try database.execute("INSERT INTO sync_state(source_id,generation) VALUES(?,?) ON CONFLICT(source_id) DO UPDATE SET generation=excluded.generation", [.text(snapshot.sourceID), .integer(Int64(clamping: generation))])
        }
        return true
    }

    public func recordFailure(sourceID: String, category: RefreshFailure, generation requested: UInt64, now: Date = .now) throws {
        guard requested == generation else { return }
        try database.execute("INSERT INTO source_failures(source_id,category,failed_at) VALUES(?,?,?) ON CONFLICT(source_id) DO UPDATE SET category=excluded.category,failed_at=excluded.failed_at", [.text(sourceID), .text(category.rawValue), .number(now.timeIntervalSince1970)])
    }

    public func setSelected(sourceID: String, calendarID: String, selected: Bool) throws {
        try database.execute("INSERT INTO selected_calendars(source_id,calendar_id,selected) VALUES(?,?,?) ON CONFLICT(source_id,calendar_id) DO UPDATE SET selected=excluded.selected", [.text(sourceID), .text(calendarID), .integer(selected ? 1 : 0)])
        generation &+= 1
    }

    public func state() throws -> LocalState {
        let failures = try database.query("SELECT source_id,category,failed_at FROM source_failures").map { row -> SourceFailureRecord in
            guard let id = row["source_id"]?.string, let raw = row["category"]?.string, let category = RefreshFailure(rawValue: raw), let time = row["failed_at"]?.number else { throw LocalDataError.corruptPayload }
            return SourceFailureRecord(sourceID: id, category: category, failedAt: Date(timeIntervalSince1970: time))
        }
        let selections = try database.query("SELECT source_id,calendar_id,selected FROM selected_calendars")
        var snapshots: [SourceSnapshot] = []
        for row in try database.query("SELECT payload,failure_category FROM event_snapshots ORDER BY source_id") {
            var snapshot: SourceSnapshot = try decode(row["payload"]?.string)
            snapshot.failureCategory = failures.first(where: { $0.sourceID == snapshot.sourceID })?.category.rawValue
            for index in snapshot.calendars.indices {
                if let selection = selections.first(where: { $0["source_id"]?.string == snapshot.sourceID && $0["calendar_id"]?.string == snapshot.calendars[index].id }) {
                    snapshot.calendars[index].isSelected = selection["selected"]?.integer == 1
                }
            }
            snapshots.append(snapshot)
        }
        let rooms: [SavedRoom] = try database.query("SELECT payload FROM saved_rooms ORDER BY rowid").map { try decode($0["payload"]?.string) }
        let hidden = Set(try database.query("SELECT occurrence_id FROM hidden_occurrences").compactMap { $0["occurrence_id"]?.string })
        var links: [String: MeetingURL] = [:]
        for row in try database.query("SELECT occurrence_id,url FROM local_event_links") {
            guard let id = row["occurrence_id"]?.string, let url = row["url"]?.string else { throw LocalDataError.corruptPayload }
            links[id] = try MeetingURL(url)
        }
        var choices: [String: MeetingURL] = [:]
        for row in try database.query("SELECT occurrence_id,url FROM chosen_links") {
            if let id = row["occurrence_id"]?.string, let url = row["url"]?.string { choices[id] = try MeetingURL(url) }
        }
        return LocalState(snapshots: snapshots, rooms: rooms, hidden: hidden, localLinks: links, failures: failures, chosenLinks: choices)
    }

    public func saveRoom(_ room: SavedRoom) throws {
        guard room.link.canOpenInBrowser else { throw LocalDataError.invalidURL }
        let duplicates = try database.query("SELECT id FROM saved_rooms WHERE url=? AND id<>?", [.text(room.link.value), .text(room.id)])
        guard duplicates.isEmpty else { throw LocalDataError.duplicateRoom }
        let checked = try SavedRoom(id: room.id, name: room.name, link: room.link, hostLabel: room.hostLabel, destination: room.destination)
        try database.execute("INSERT INTO saved_rooms(id,url,payload) VALUES(?,?,?) ON CONFLICT(id) DO UPDATE SET url=excluded.url,payload=excluded.payload", [.text(checked.id), .text(checked.link.value), .text(try encode(checked))])
    }

    public func deleteRoom(id: String) throws { try database.execute("DELETE FROM saved_rooms WHERE id=?", [.text(id)]) }

    public func setHidden(_ ids: [String], hidden: Bool, now: Date) throws {
        try database.transaction {
            for id in ids {
                if hidden { try database.execute("INSERT OR IGNORE INTO hidden_occurrences(occurrence_id,hidden_at) VALUES(?,?)", [.text(id), .number(now.timeIntervalSince1970)]) }
                else { try database.execute("DELETE FROM hidden_occurrences WHERE occurrence_id=?", [.text(id)]) }
            }
        }
    }

    public func setLocalLink(_ link: MeetingURL, occurrenceID: String) throws {
        guard link.canOpenInBrowser else { throw LocalDataError.invalidURL }
        try database.execute("INSERT INTO local_event_links(occurrence_id,url) VALUES(?,?) ON CONFLICT(occurrence_id) DO UPDATE SET url=excluded.url", [.text(occurrenceID), .text(link.value)])
    }

    public func saveMeetingDraft(_ draft: MeetingDraft) throws {
        try Task.checkCancellation()
        try database.execute("INSERT INTO drafts(id,payload,updated_at) VALUES('meeting',?,?) ON CONFLICT(id) DO UPDATE SET payload=excluded.payload,updated_at=excluded.updated_at", [.text(try encode(draft)), .number(Date().timeIntervalSince1970)])
    }
    public func meetingDraft() throws -> MeetingDraft? {
        guard let row = try database.query("SELECT payload FROM drafts WHERE id='meeting'").first else { return nil }
        return try decode(row["payload"]?.string)
    }

    public func saveRoomDraft(_ draft: RoomDraft) throws {
        try Task.checkCancellation()
        try database.execute("INSERT INTO drafts(id,payload,updated_at) VALUES('room',?,?) ON CONFLICT(id) DO UPDATE SET payload=excluded.payload,updated_at=excluded.updated_at", [.text(try encode(draft)), .number(Date().timeIntervalSince1970)])
    }
    public func roomDraft() throws -> RoomDraft? {
        guard let row = try database.query("SELECT payload FROM drafts WHERE id='room'").first else { return nil }
        return try decode(row["payload"]?.string)
    }

    public func providerConnections() throws -> [ProviderConnection] {
        try database.query("SELECT payload FROM provider_connections ORDER BY rowid").map { try decode($0["payload"]?.string) }
    }

    public func commitProviderConnection(_ connection: ProviderConnection, replacing previous: ProviderConnection?) throws {
        try Task.checkCancellation()
        try database.transaction {
            let current = try providerConnections()
            guard !current.contains(where: { $0.subject == connection.subject && $0.id != connection.id }) else { throw ProviderError.alreadyConnected }
            if let previous {
                try updateProviderConnection(connection, expected: previous)
                try enqueueUnreferencedCredential(previous.credentialReference)
            }
            else {
                try database.execute("INSERT INTO provider_connections(id,subject,revision,payload) VALUES(?,?,?,?)", [.text(connection.id), .text(connection.subject), .text(connection.revision), .text(try encode(connection))])
            }
        }
    }

    public func updateProviderConnection(_ connection: ProviderConnection, expected previous: ProviderConnection) throws {
        guard connection.id == previous.id, connection.subject == previous.subject else { throw ProviderError.wrongAccount }
        var updated = connection; updated.revision = UUID().uuidString
        try database.execute("UPDATE provider_connections SET payload=?,revision=? WHERE id=? AND revision=?", [.text(try encode(updated)), .text(updated.revision), .text(connection.id), .text(previous.revision)])
        guard try database.query("SELECT changes() AS count").first?["count"]?.integer == 1 else { throw ProviderError.stale }
    }

    public func disconnectProvider(_ connection: ProviderConnection) throws {
        var disconnected = connection; disconnected.health = .disconnected
        try database.transaction {
            try updateProviderConnection(disconnected, expected: connection)
            try enqueueUnreferencedCredential(connection.credentialReference)
        }
    }
    public func queueCredentialCleanup(_ reference: String) throws {
        try database.transaction { try enqueueUnreferencedCredential(reference) }
    }
    private func enqueueUnreferencedCredential(_ reference: String) throws {
        guard try !providerConnections().contains(where: { $0.isActive && $0.credentialReference == reference }) else { return }
        try database.execute("INSERT OR IGNORE INTO credential_cleanup(reference) VALUES(?)", [.text(reference)])
    }
    public func credentialCleanupReferences() throws -> [String] {
        try database.query("SELECT reference FROM credential_cleanup").compactMap { $0["reference"]?.string }
    }
    public func finishCredentialCleanup(_ reference: String) throws {
        try database.execute("DELETE FROM credential_cleanup WHERE reference=?", [.text(reference)])
    }

    public func meetingPreferences() throws -> MeetingPreferences {
        guard let row = try database.query("SELECT payload FROM meeting_settings WHERE id='routing'").first else { return MeetingPreferences() }
        return try decode(row["payload"]?.string)
    }
    public func saveMeetingPreferences(_ preferences: MeetingPreferences) throws {
        try Task.checkCancellation()
        guard preferences.defaultRoute.isValid, preferences.roomRoutes.values.allSatisfy(\.isValid), preferences.eventRoutes.values.allSatisfy(\.isValid) else { throw LocalDataError.invalidURL }
        for rule in preferences.rules { _ = try MeetLinkRule(id: rule.id, pathPrefix: rule.pathPrefix, label: rule.label, route: rule.route) }
        try database.execute("INSERT INTO meeting_settings(id,payload) VALUES('routing',?) ON CONFLICT(id) DO UPDATE SET payload=excluded.payload", [.text(try encode(preferences))])
    }
    public func chooseLink(_ link: MeetingURL, occurrenceID: String) throws {
        try Task.checkCancellation()
        guard link.canOpenInBrowser else { throw LocalDataError.invalidURL }
        try database.execute("INSERT INTO chosen_links(occurrence_id,url) VALUES(?,?) ON CONFLICT(occurrence_id) DO UPDATE SET url=excluded.url", [.text(occurrenceID), .text(link.value)])
    }
    public func removeLocalLink(occurrenceID: String) throws {
        try database.execute("DELETE FROM local_event_links WHERE occurrence_id=?", [.text(occurrenceID)])
    }

    func encode<T: Encodable>(_ value: T) throws -> String {
        let encoder = JSONEncoder(); encoder.outputFormatting = [.sortedKeys]
        return String(decoding: try encoder.encode(value), as: UTF8.self)
    }
    func decode<T: Decodable>(_ value: String?) throws -> T {
        guard let value else { throw LocalDataError.corruptPayload }
        do { return try JSONDecoder().decode(T.self, from: Data(value.utf8)) }
        catch { throw LocalDataError.corruptPayload }
    }
}
