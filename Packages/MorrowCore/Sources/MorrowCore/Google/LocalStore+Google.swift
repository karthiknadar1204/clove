import Foundation

extension LocalStore {
    /// Reads one account/calendar cursor without exposing provider credentials.
    public func googleCache(connectionID: String, calendarID: String) throws -> GoogleCalendarCache? {
        let source = GoogleCalendarIdentity.sourceID(connectionID: connectionID, calendarID: calendarID)
        guard let row = try database.query("SELECT payload FROM google_calendar_cache WHERE source_id=?", [.text(source)]).first else { return nil }
        return try decode(row["payload"]?.string)
    }
    /// Commits a cursor and complete snapshot atomically, rejecting a late reply.
    public func commitGoogleCache(_ cache: GoogleCalendarCache, expected previous: GoogleCalendarCache?, connection: ProviderConnection) throws {
        try Task.checkCancellation()
        let snapshot = cache.snapshot
        guard snapshot.sourceID == GoogleCalendarIdentity.sourceID(connectionID: connection.id, calendarID: cache.calendarID),
              snapshot.accountID == connection.subject, cache.connectionID == connection.id,
              snapshot.calendars.count == 1, snapshot.calendars.first?.id == cache.calendarID,
              !snapshot.windows.isEmpty, snapshot.windows.count <= 2,
              snapshot.windows.allSatisfy({ $0.end > $0.start && $0.end.timeIntervalSince($0.start) <= 93 * 86400 }),
              snapshot.events.allSatisfy({ $0.identity.sourceID == snapshot.sourceID && $0.identity.accountID == connection.subject && $0.identity.calendarID == cache.calendarID && $0.span.valid }) else { throw ProviderError.invalidResponse }
        try database.transaction {
            guard let current = try providerConnections().first(where: { $0.id == connection.id }), current.isActive,
                  current.revision == connection.revision, current.credentialReference == connection.credentialReference,
                  current.selectedCalendarIDs.contains(cache.calendarID), current.subject == connection.subject else { throw ProviderError.stale }
            let actual = try googleCache(connectionID: connection.id, calendarID: cache.calendarID)
            guard actual?.revision == previous?.revision else { throw ProviderError.stale }
            try database.execute("INSERT INTO google_calendar_cache(source_id,revision,payload) VALUES(?,?,?) ON CONFLICT(source_id) DO UPDATE SET revision=excluded.revision,payload=excluded.payload", [.text(snapshot.sourceID), .text(cache.revision), .text(try encode(cache))])
            try database.execute("INSERT INTO sources(id,name,account_id) VALUES(?,?,?) ON CONFLICT(id) DO UPDATE SET name=excluded.name,account_id=excluded.account_id", [.text(snapshot.sourceID), .text(snapshot.sourceName), .text(snapshot.accountID)])
            try database.execute("INSERT INTO selected_calendars(source_id,calendar_id,selected) VALUES(?,?,1) ON CONFLICT(source_id,calendar_id) DO UPDATE SET selected=1", [.text(snapshot.sourceID), .text(cache.calendarID)])
            try database.execute("INSERT INTO event_snapshots(source_id,payload,last_success,failure_category) VALUES(?,?,?,NULL) ON CONFLICT(source_id) DO UPDATE SET payload=excluded.payload,last_success=excluded.last_success,failure_category=NULL", [.text(snapshot.sourceID), .text(try encode(snapshot)), .number(snapshot.lastSuccess.timeIntervalSince1970)])
            try database.execute("DELETE FROM source_failures WHERE source_id=?", [.text(snapshot.sourceID)])
        }
    }
    /// Keeps the previous snapshot and cursor when Google cannot complete a refresh.
    public func recordGoogleFailure(connectionID: String, calendarID: String, error: ProviderError) throws {
        let source = GoogleCalendarIdentity.sourceID(connectionID: connectionID, calendarID: calendarID)
        let category: RefreshFailure = [.missingPermission, .revoked].contains(error) ? .permissionDenied : .calendarReadFailed
        try database.execute("INSERT INTO source_failures(source_id,category,failed_at) VALUES(?,?,?) ON CONFLICT(source_id) DO UPDATE SET category=excluded.category,failed_at=excluded.failed_at", [.text(source), .text(category.rawValue), .number(Date().timeIntervalSince1970)])
    }
    /// Saves the local draft without a provider mutation.
    public func saveGoogleDraft(_ draft: GoogleEventDraft) throws {
        try database.execute("INSERT INTO drafts(id,payload,updated_at) VALUES('google-event',?,?) ON CONFLICT(id) DO UPDATE SET payload=excluded.payload,updated_at=excluded.updated_at", [.text(try encode(draft)), .number(Date().timeIntervalSince1970)])
    }
    public func googleDraft() throws -> GoogleEventDraft? {
        guard let row = try database.query("SELECT payload FROM drafts WHERE id='google-event'").first else { return nil }; return try decode(row["payload"]?.string)
    }
    /// Restores acceptance data only if no later writer has changed the retained draft.
    public func replaceGoogleDraft(_ replacement: GoogleEventDraft?, expected: GoogleEventDraft) throws -> Bool {
        var replaced = false
        try database.transaction {
            guard try googleDraft() == expected else { return }
            if let replacement { try saveGoogleDraft(replacement) }
            else { try database.execute("DELETE FROM drafts WHERE id='google-event'") }
            replaced = true
        }
        return replaced
    }
    /// Retains write identity even if the connection is disconnected while a request is in flight.
    public func saveGoogleOperation(_ operation: GoogleCreationOperation) throws {
        try database.transaction {
            try database.execute("INSERT INTO google_operations(id,connection_id,payload) VALUES(?,?,?) ON CONFLICT(id) DO UPDATE SET payload=excluded.payload", [.text(operation.id), .text(operation.connectionID), .text(try encode(operation))])
            if operation.state == .succeeded, let draft = operation.draft, let retained = try googleDraft() {
                var completed = draft
                completed.editingOperationID = operation.id
                if retained == draft || retained == completed { try saveGoogleDraft(completed) }
            }
        }
    }
    public func googleOperations() throws -> [GoogleCreationOperation] {
        try database.query("SELECT payload FROM google_operations ORDER BY rowid DESC").map { try decode($0["payload"]?.string) }
    }
    public func googleAssociations() throws -> [GoogleCalendarAssociation] {
        try database.query("SELECT payload FROM google_associations").map { try decode($0["payload"]?.string) }
    }
    /// Only an explicit selection can establish a source association.
    public func saveGoogleAssociation(_ association: GoogleCalendarAssociation) throws {
        guard !association.localSourceID.hasPrefix("google/"),
              let local = try state().snapshots.first(where: { $0.sourceID == association.localSourceID }),
              local.calendars.contains(where: { $0.id == association.localCalendarID }),
              let connection = try providerConnections().first(where: { $0.id == association.connectionID }), connection.isActive,
              connection.calendars.contains(where: { $0.id == association.googleCalendarID }) else { throw ProviderError.invalidEvent }
        try database.execute("INSERT INTO google_associations(id,payload) VALUES(?,?) ON CONFLICT(id) DO UPDATE SET payload=excluded.payload", [.text(association.id), .text(try encode(association))])
    }
    public func removeGoogleAssociation(_ id: String) throws { try database.execute("DELETE FROM google_associations WHERE id=?", [.text(id)]) }
}
