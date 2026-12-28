import Foundation

public actor ProviderConnectionManager {
    private let store: LocalStore
    private let credentials: any CredentialStore
    private let client: any GoogleConnectionClient
    private var revisions: [String: UInt64] = [:]
    private var checks: [String: Task<Void, Error>] = [:]
    public init(store: LocalStore, credentials: any CredentialStore, client: any GoogleConnectionClient) {
        self.store = store; self.credentials = credentials; self.client = client
    }

    public func connections() async throws -> [ProviderConnection] { try await store.providerConnections() }

    public func connect(tokens: ProviderTokens, replacing id: String? = nil) async throws -> ProviderConnection {
        let previous = try await connections().first { $0.id == id }
        if id != nil && previous == nil { throw ProviderError.stale }
        let revision = id.map { revisions[$0, default: 0] }
        guard GoogleScopes.permitsRead(tokens.scopes) else { throw ProviderError.missingPermission }
        guard !tokens.refreshToken.isEmpty else { throw ProviderError.revoked }
        let profile = try await client.inspect(accessToken: tokens.accessToken)
        try Task.checkCancellation()
        if let previous, previous.subject != profile.subject { throw ProviderError.wrongAccount }
        if let id, revisions[id, default: 0] != revision { throw ProviderError.stale }
        let reference = "google-grant-" + UUID().uuidString
        let selected = previous.map { $0.selectedCalendarIDs.intersection(Set(profile.calendars.map(\.id))) } ?? Set(profile.calendars.map(\.id))
        let connection = ProviderConnection(id: previous?.id ?? UUID().uuidString, subject: profile.subject, email: profile.email,
            credentialReference: reference, scopes: tokens.scopes, calendars: profile.calendars, selectedCalendarIDs: selected, lastChecked: .now)
        try await credentials.save(JSONEncoder().encode(tokens), reference: reference)
        do {
            try Task.checkCancellation()
            if let id, revisions[id, default: 0] != revision { throw ProviderError.stale }
            try await store.commitProviderConnection(connection, replacing: previous)
        } catch {
            try await store.queueCredentialCleanup(reference)
            try await cleanupCredentials()
            throw error
        }
        revisions[connection.id, default: 0] &+= 1
        checks[connection.id]?.cancel(); checks[connection.id] = nil
        try await cleanupCredentials()
        return connection
    }

    public func check(_ id: String) async throws {
        if let check = checks[id] { return try await check.value }
        let revision = revisions[id, default: 0]
        let task = Task { try await self.performCheck(id) }
        checks[id] = task
        defer { if revisions[id, default: 0] == revision { checks[id] = nil } }
        try await task.value
    }

    private func performCheck(_ id: String) async throws {
        guard var connection = try await connections().first(where: { $0.id == id }), connection.isActive else { throw ProviderError.stale }
        let revision = revisions[id, default: 0]
        let original = connection
        do {
            guard let data = try await credentials.read(connection.credentialReference),
                  var tokens = try? JSONDecoder().decode(ProviderTokens.self, from: data) else { throw ProviderError.revoked }
            if tokens.expiresAt <= Date().addingTimeInterval(60) {
                tokens = try await client.refresh(tokens)
                try Task.checkCancellation()
                guard revisions[id, default: 0] == revision else { throw ProviderError.stale }
                try await credentials.save(JSONEncoder().encode(tokens), reference: connection.credentialReference)
                if revisions[id, default: 0] != revision {
                    try await store.queueCredentialCleanup(connection.credentialReference)
                    try await cleanupCredentials()
                    throw ProviderError.stale
                }
            }
            guard GoogleScopes.permitsRead(tokens.scopes) else { throw ProviderError.missingPermission }
            let profile = try await client.inspect(accessToken: tokens.accessToken)
            try Task.checkCancellation()
            guard revision == revisions[id, default: 0] else { throw ProviderError.stale }
            guard profile.subject == connection.subject else { throw ProviderError.wrongAccount }
            connection.email = profile.email; connection.calendars = profile.calendars
            connection.selectedCalendarIDs.formIntersection(Set(profile.calendars.map(\.id)))
            connection.health = .ready; connection.lastChecked = .now
            try await store.updateProviderConnection(connection, expected: original)
        } catch {
            guard !Task.isCancelled, revisions[id, default: 0] == revision else { throw ProviderError.stale }
            let safe = error as? ProviderError ?? .offline
            connection.health = switch safe {
            case .revoked, .wrongAccount: .reconnect
            case .missingPermission: .missingPermission
            case .keychain, .signing: .keychainUnavailable
            default: .temporarilyUnavailable
            }
            try await store.updateProviderConnection(connection, expected: original)
            throw safe
        }
    }

    /// Reuses the serialized refresh owner and returns an account-bound grant.
    public func access(_ id: String, requiring scopes: Set<String>) async throws -> GoogleAccess {
        try await check(id)
        guard let connection = try await connections().first(where: { $0.id == id }), connection.isActive else { throw ProviderError.stale }
        let revision = revisions[id, default: 0]
        guard let data = try await credentials.read(connection.credentialReference),
              let tokens = try? JSONDecoder().decode(ProviderTokens.self, from: data) else { throw ProviderError.revoked }
        guard scopes.isSubset(of: tokens.scopes) else { throw ProviderError.missingPermission }
        let current = try await connections().first { $0.id == id }
        guard revisions[id, default: 0] == revision, current?.revision == connection.revision, current?.isActive == true else { throw ProviderError.stale }
        return GoogleAccess(connection: connection, token: tokens.accessToken)
    }

    public func selectCalendar(connectionID: String, calendarID: String, selected: Bool) async throws {
        guard var connection = try await connections().first(where: { $0.id == connectionID }), connection.calendars.contains(where: { $0.id == calendarID }) else { throw ProviderError.stale }
        let original = connection
        revisions[connectionID, default: 0] &+= 1
        checks[connectionID]?.cancel(); checks[connectionID] = nil
        if selected { connection.selectedCalendarIDs.insert(calendarID) } else { connection.selectedCalendarIDs.remove(calendarID) }
        try await store.updateProviderConnection(connection, expected: original)
    }

    public func disconnect(_ id: String, revokeAtGoogle: Bool) async throws {
        guard let connection = try await connections().first(where: { $0.id == id }) else { throw ProviderError.stale }
        revisions[id, default: 0] &+= 1
        checks[id]?.cancel(); checks[id] = nil
        if revokeAtGoogle {
            guard let data = try await credentials.read(connection.credentialReference),
                  let tokens = try? JSONDecoder().decode(ProviderTokens.self, from: data) else { throw ProviderError.revoked }
            try await client.revoke(token: tokens.refreshToken)
        }
        try await store.disconnectProvider(connection)
        try await cleanupCredentials()
    }
    public func pendingCleanupCount() async throws -> Int { try await store.credentialCleanupReferences().count }

    public func cleanupCredentials() async throws {
        for reference in try await store.credentialCleanupReferences() {
            try await credentials.remove(reference)
            try await store.finishCredentialCleanup(reference)
        }
    }

}
