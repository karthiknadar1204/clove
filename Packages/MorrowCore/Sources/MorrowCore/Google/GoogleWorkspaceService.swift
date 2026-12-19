import Foundation

/// Owns Google sync and durable writes; the connection manager alone owns tokens.
public actor GoogleWorkspaceService {
    private let store: LocalStore
    private let connections: ProviderConnectionManager
    private let client: any GoogleWorkspaceClient
    private var syncing: Set<String> = []
    private var writing = false
    public init(store: LocalStore, connections: ProviderConnectionManager, client: any GoogleWorkspaceClient = GoogleWorkspaceAPI()) { self.store = store; self.connections = connections; self.client = client }

    public func sync(connectionID: String, windows: [LoadedWindow]) async throws {
        guard syncing.insert(connectionID).inserted else { return }
        defer { syncing.remove(connectionID) }
        let access: GoogleAccess
        do { access = try await connections.access(connectionID, requiring: [GoogleScopes.calendarList, GoogleScopes.events]) }
        catch {
            if let previous = try await store.providerConnections().first(where: { $0.id == connectionID }) {
                for id in previous.selectedCalendarIDs { try await store.recordGoogleFailure(connectionID: connectionID, calendarID: id, error: error as? ProviderError ?? .offline) }
            }
            throw error
        }
        var firstFailure: ProviderError?
        for calendar in access.connection.calendars where access.connection.selectedCalendarIDs.contains(calendar.id) {
            try Task.checkCancellation()
            do {
                let previous = try await store.googleCache(connectionID: connectionID, calendarID: calendar.id)
                let cursor: GoogleChangeCursor
                var resetCursor = false
                do { cursor = try await client.changes(calendarID: calendar.id, cursor: previous?.cursor, token: access.token) }
                catch ProviderError.cursorExpired { resetCursor = true; cursor = try await client.changes(calendarID: calendar.id, cursor: nil, token: access.token) }
                let allowsModifications = calendar.accessRole == "owner" && access.connection.scopes.contains(GoogleScopes.ownedEvents)
                let cachedCalendar = previous?.snapshot.calendars.first
                let reload = resetCursor || previous?.recordVersion != GoogleCalendarCache.currentRecordVersion || cursor.changed
                    || previous?.snapshot.windows != windows || cachedCalendar?.timeZoneID != (calendar.timeZoneID ?? TimeZone.current.identifier)
                    || cachedCalendar?.allowsModifications != allowsModifications
                let events: [CalendarOccurrence]
                if reload {
                    let records = try await client.events(calendarID: calendar.id, windows: windows, timeZone: calendar.timeZoneID ?? TimeZone.current.identifier, token: access.token)
                    events = try records.filter { $0.status != "cancelled" }.map { record in
                        guard let occurrence = record.occurrence(connection: access.connection, calendar: calendar) else { throw ProviderError.invalidResponse }; return occurrence
                    }
                } else { events = previous?.snapshot.events ?? [] }
                let source = GoogleCalendarIdentity.sourceID(connectionID: connectionID, calendarID: calendar.id)
                let descriptor = SourceCalendar(id: calendar.id, sourceID: source, accountID: access.connection.subject, name: calendar.name, sourceName: "Google Calendar · " + access.connection.email, timeZoneID: calendar.timeZoneID ?? TimeZone.current.identifier, allowsModifications: allowsModifications)
                let snapshot = SourceSnapshot(sourceID: source, sourceName: descriptor.sourceName, accountID: access.connection.subject, calendars: [descriptor], events: events, windows: windows, lastSuccess: .now)
                try await store.commitGoogleCache(GoogleCalendarCache(connectionID: connectionID, calendarID: calendar.id, cursor: cursor.next, snapshot: snapshot), expected: previous, connection: access.connection)
            } catch {
                let safe = error as? ProviderError ?? .storage
                if safe != .stale { try await store.recordGoogleFailure(connectionID: connectionID, calendarID: calendar.id, error: safe) }
                if [.stale, .revoked, .cancelled, .quota].contains(safe) { throw safe }
                if firstFailure == nil { firstFailure = safe }
            }
        }
        if let firstFailure { throw firstFailure }
    }
    public func operations() async throws -> [GoogleCreationOperation] { try await store.googleOperations() }
    public func createMeet(connectionID: String) async throws -> GoogleCreationOperation {
        guard !writing else { throw ProviderError.stale }; writing = true; defer { writing = false }
        let access = try await connections.access(connectionID, requiring: [GoogleScopes.meetCreation])
        try await requireNoUnknown(connectionID)
        var operation = GoogleCreationOperation(connection: access.connection, kind: .meet)
        try await store.saveGoogleOperation(operation)
        do {
            let result = try await client.createSpace(token: access.token)
            operation.meetLink = result.link; operation.spaceName = result.name; operation.state = .succeeded
        } catch { classify(error, operation: &operation) }
        try await store.saveGoogleOperation(operation)
        return operation
    }
    public func createEvent(draft: GoogleEventDraft, editing: GoogleCreationOperation? = nil) async throws -> GoogleCreationOperation {
        guard !writing else { throw ProviderError.stale }; writing = true; defer { writing = false }
        let draft = try draft.validated()
        guard draft.editingOperationID == nil || draft.editingOperationID == editing?.id else { throw ProviderError.stale }
        let access = try await connections.access(draft.connectionID, requiring: [GoogleScopes.ownedEvents])
        try await requireNoUnknown(draft.connectionID)
        guard let calendar = access.connection.calendars.first(where: { $0.id == draft.calendarID }), calendar.accessRole == "owner",
              (draft.scheduling?.conference ?? .googleMeet) != .googleMeet || calendar.supportsMeet == true else { throw ProviderError.unsupported }
        if let editing {
            guard editing.connectionID == draft.connectionID, editing.subject == access.connection.subject, editing.draft?.calendarID == draft.calendarID, editing.state == .succeeded, editing.event != nil else { throw ProviderError.stale }
            guard editing.event?.recurringEventId == nil, editing.event?.recurrence?.isEmpty != false,
                  editing.event?.start?.instant() != nil, editing.event?.end?.instant() != nil,
                  draft.guests.isEmpty else { throw ProviderError.unsupported }
        }
        var operation = GoogleCreationOperation(connection: access.connection, kind: editing == nil ? .event : .edit, draft: draft, editing: editing?.event)
        try await store.saveGoogleDraft(draft); try await store.saveGoogleOperation(operation)
        do {
            let event = try await (editing == nil ? client.insert(operation, token: access.token) : client.patch(operation, token: access.token))
            guard event.id == operation.eventID else { throw ProviderError.invalidResponse }
            operation.event = event; operation.meetLink = event.meetLink; operation.state = .succeeded
            operation.invitationRequestAccepted = draft.guests.isEmpty ? nil : true
        } catch { classify(error, operation: &operation) }
        try await store.saveGoogleOperation(operation)
        return operation
    }
    /// Reconciles one known event ID. It never creates an event or another Meet space.
    public func reconcile(operationID: String) async throws -> GoogleCreationOperation {
        guard !writing else { throw ProviderError.stale }; writing = true; defer { writing = false }
        guard var operation = try await store.googleOperations().first(where: { $0.id == operationID }) else { throw ProviderError.notFound }
        guard operation.kind != .meet, let draft = operation.draft, let id = operation.eventID else { throw ProviderError.unknownOutcome }
        let access = try await connections.access(operation.connectionID, requiring: [GoogleScopes.events])
        guard access.connection.subject == operation.subject else { throw ProviderError.wrongAccount }
        guard access.connection.calendars.contains(where: { $0.id == draft.calendarID && $0.accessRole == "owner" }) else { throw ProviderError.missingPermission }
        let event: GoogleEventRecord
        do { event = try await client.event(calendarID: draft.calendarID, eventID: id, token: access.token) }
        catch ProviderError.notFound where operation.kind == .delete {
            operation.state = .succeeded; operation.failure = nil; try await store.saveGoogleOperation(operation); return operation
        }
        catch ProviderError.notFound where operation.kind == .event {
            operation.state = .failed; operation.failure = ProviderError.notFound.rawValue
            try await store.saveGoogleOperation(operation); return operation
        }
        if operation.kind == .delete, event.status == "cancelled" {
            operation.state = .succeeded; operation.failure = nil; try await store.saveGoogleOperation(operation); return operation
        }
        if operation.kind == .delete { throw ProviderError.unknownOutcome }
        guard event.id == id, event.status != "cancelled" else { throw ProviderError.notFound }
        if operation.kind == .event { guard event.operationID == operation.id else { throw ProviderError.conflict } }
        if operation.kind == .edit, operation.state != .succeeded {
            guard event.matches(draft) else { throw ProviderError.unknownOutcome }
        }
        operation.event = event; operation.meetLink = event.meetLink; operation.state = .succeeded; operation.failure = nil
        try await store.saveGoogleOperation(operation); return operation
    }
    /// An explicit retry reuses the same event ID after a read found no matching event.
    public func retryEvent(operationID: String) async throws -> GoogleCreationOperation {
        guard !writing else { throw ProviderError.stale }; writing = true; defer { writing = false }
        guard var operation = try await store.googleOperations().first(where: { $0.id == operationID }), operation.kind == .event,
              [.sending, .unknown, .failed].contains(operation.state), let draft = operation.draft, let id = operation.eventID else { throw ProviderError.unsupported }
        let access = try await connections.access(operation.connectionID, requiring: [GoogleScopes.events, GoogleScopes.ownedEvents])
        guard access.connection.subject == operation.subject else { throw ProviderError.wrongAccount }
        guard let calendar = access.connection.calendars.first(where: { $0.id == draft.calendarID }), calendar.accessRole == "owner",
              (draft.scheduling?.conference ?? .googleMeet) != .googleMeet || calendar.supportsMeet == true else { throw ProviderError.unsupported }
        do { _ = try await client.event(calendarID: draft.calendarID, eventID: id, token: access.token); throw ProviderError.conflict }
        catch ProviderError.notFound { }
        operation.state = .sending; try await store.saveGoogleOperation(operation)
        do {
            let event = try await client.insert(operation, token: access.token)
            guard event.id == id else { throw ProviderError.invalidResponse }
            operation.event = event; operation.meetLink = event.meetLink; operation.state = .succeeded; operation.failure = nil
            operation.invitationRequestAccepted = draft.guests.isEmpty ? nil : true
        } catch { classify(error, operation: &operation) }
        try await store.saveGoogleOperation(operation); return operation
    }
    /// Keeps an unknown record while the user explicitly acknowledges a separate new action.
    public func acknowledgeSeparateAction(operationID: String) async throws {
        guard !writing, var operation = try await store.googleOperations().first(where: { $0.id == operationID }), [.unknown, .sending].contains(operation.state) else { throw ProviderError.stale }
        operation.state = .abandoned; try await store.saveGoogleOperation(operation)
    }
    public func loadEvent(connectionID: String, calendarID: String, eventID: String) async throws -> GoogleEventRecord {
        let access = try await connections.access(connectionID, requiring: [GoogleScopes.events])
        guard access.connection.calendars.contains(where: { $0.id == calendarID }) else { throw ProviderError.notFound }
        let event = try await client.event(calendarID: calendarID, eventID: eventID, token: access.token)
        guard event.id == eventID, event.status != "cancelled" else { throw ProviderError.notFound }
        return event
    }
    public func conflictCoverage(connectionID: String, window: LoadedWindow) async throws -> [ConflictCalendarCoverage] {
        let access = try await connections.access(connectionID, requiring: [GoogleScopes.events, GoogleScopes.calendarList])
        var result: [ConflictCalendarCoverage] = []
        for calendar in access.connection.calendars where access.connection.selectedCalendarIDs.contains(calendar.id) {
            let source = GoogleCalendarIdentity.sourceID(connectionID: connectionID, calendarID: calendar.id)
            do {
                let records = try await client.events(calendarID: calendar.id, windows: [window], timeZone: calendar.timeZoneID ?? "UTC", token: access.token)
                let values = try records.filter { $0.status != "cancelled" }.map { record in
                    guard let occurrence = record.occurrence(connection: access.connection, calendar: calendar) else { throw ProviderError.invalidResponse }; return occurrence
                }
                result.append(ConflictCalendarCoverage(sourceID: source, calendarID: calendar.id, window: window, events: values, checkedAt: .now, error: nil))
            } catch {
                result.append(ConflictCalendarCoverage(sourceID: source, calendarID: calendar.id, window: window, events: [], checkedAt: .now, error: (error as? ProviderError ?? .offline).rawValue))
            }
        }
        return result
    }
    public func saveScheduledEvent(draft: GoogleEventDraft, target: GoogleEventRecord? = nil) async throws -> GoogleCreationOperation {
        guard !writing else { throw ProviderError.stale }; writing = true; defer { writing = false }
        let draft = try draft.validated()
        guard let rich = draft.scheduling else { throw ProviderError.invalidEvent }
        let access = try await connections.access(draft.connectionID, requiring: [GoogleScopes.ownedEvents])
        try await requireNoUnknown(draft.connectionID)
        guard let calendar = access.connection.calendars.first(where: { $0.id == draft.calendarID }), calendar.accessRole == "owner",
              rich.conference != .googleMeet || calendar.supportsMeet == true else { throw ProviderError.unsupported }
        if let target {
            let current = try await requireWritable(target, draft: draft, access: access)
            try current.validateSchedulingEdit(rich, calendarZone: calendar.timeZoneID ?? draft.timeZoneID)
            if rich.replaceGuests { guard draft.invitationsConfirmed else { throw ProviderError.invalidEvent } }
        }
        var operation = GoogleCreationOperation(connection: access.connection, kind: target == nil ? .event : .edit, draft: draft, editing: target)
        try await store.saveGoogleOperation(operation)
        do {
            let event = try await (target == nil ? client.insert(operation, token: access.token) : client.patch(operation, token: access.token))
            guard event.id == operation.eventID else { throw ProviderError.invalidResponse }
            operation.event = event; operation.meetLink = event.meetLink; operation.state = .succeeded
            operation.invitationRequestAccepted = draft.invitationsConfirmed && (!draft.guests.isEmpty || rich.replaceGuests) ? true : nil
        } catch { classify(error, operation: &operation) }
        try await store.saveGoogleOperation(operation)
        return operation
    }
    public func deleteScheduledEvent(draft: GoogleEventDraft, target: GoogleEventRecord) async throws -> GoogleCreationOperation {
        guard !writing else { throw ProviderError.stale }; writing = true; defer { writing = false }
        let access = try await connections.access(draft.connectionID, requiring: [GoogleScopes.ownedEvents])
        try await requireNoUnknown(draft.connectionID); try await requireWritable(target, draft: draft, access: access)
        guard let rich = draft.scheduling else { throw ProviderError.invalidEvent }
        if target.recurringEventId != nil { guard rich.scope == .occurrence else { throw ProviderError.unsupported } }
        if target.recurrence?.isEmpty == false { guard rich.scope == .series else { throw ProviderError.unsupported } }
        var operation = GoogleCreationOperation(connection: access.connection, kind: .delete, draft: draft, editing: target)
        try await store.saveGoogleOperation(operation)
        do { try await client.delete(operation, token: access.token); operation.state = .succeeded }
        catch { classify(error, operation: &operation) }
        try await store.saveGoogleOperation(operation); return operation
    }
    public func repairConference(draft: GoogleEventDraft, target: GoogleEventRecord) async throws -> GoogleCreationOperation {
        guard !writing else { throw ProviderError.stale }; writing = true; defer { writing = false }
        let access = try await connections.access(draft.connectionID, requiring: [GoogleScopes.ownedEvents])
        try await requireNoUnknown(draft.connectionID)
        let current = try await requireWritable(target, draft: draft, access: access)
        guard target.meetLink == nil, target.conferenceState == "failure", current.meetLink == nil, current.conferenceState == "failure",
              access.connection.calendars.first(where: { $0.id == draft.calendarID })?.supportsMeet == true else { throw ProviderError.unsupported }
        var operation = GoogleCreationOperation(connection: access.connection, kind: .conferenceRepair, draft: draft, editing: target)
        let previous = try await store.googleOperations().first { $0.connectionID == draft.connectionID && $0.eventID == target.id && $0.state == .succeeded && ($0.invitationRequestAccepted != nil || $0.priorInvitationRequestAccepted != nil) }
        operation.priorInvitationRequestAccepted = previous?.invitationRequestAccepted ?? previous?.priorInvitationRequestAccepted
        try await store.saveGoogleOperation(operation)
        do {
            let event = try await client.patch(operation, token: access.token)
            guard event.id == target.id else { throw ProviderError.invalidResponse }
            operation.event = event; operation.meetLink = event.meetLink; operation.state = .succeeded
        } catch { classify(error, operation: &operation) }
        try await store.saveGoogleOperation(operation); return operation
    }
    @discardableResult
    private func requireWritable(_ target: GoogleEventRecord, draft: GoogleEventDraft, access: GoogleAccess) async throws -> GoogleEventRecord {
        guard access.connection.calendars.first(where: { $0.id == draft.calendarID })?.accessRole == "owner", target.organizer?.isSelf == true else { throw ProviderError.unsupported }
        let current = try await client.event(calendarID: draft.calendarID, eventID: target.id, token: access.token)
        guard current.id == target.id, current.status != "cancelled", current.organizer?.isSelf == true else { throw ProviderError.unsupported }
        guard let etag = target.etag, !etag.isEmpty, current.etag == etag else { throw ProviderError.changedEvent }
        return current
    }
    private func requireNoUnknown(_ connectionID: String) async throws {
        guard try await !store.googleOperations().contains(where: { $0.connectionID == connectionID && [.sending, .unknown].contains($0.state) }) else { throw ProviderError.unknownOutcome }
    }
    private func classify(_ error: any Error, operation: inout GoogleCreationOperation) {
        let safe = error as? ProviderError ?? .offline
        operation.failure = safe.rawValue
        operation.state = [.missingPermission, .revoked, .invalidEvent, .unsupported, .changedEvent, .quota, .notFound].contains(safe) ? .failed : .unknown
    }
}
