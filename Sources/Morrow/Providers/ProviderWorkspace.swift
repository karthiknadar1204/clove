import Foundation
import Observation
import CryptoKit
import MorrowCore

@Observable
@MainActor
final class ProviderWorkspace {
    enum AuthorizationOrigin {
        case accounts, settings, instant, schedule
    }

    private(set) var connections: [ProviderConnection] = []
    private(set) var configured = false
    private(set) var isAuthorizing = false
    private(set) var busy = false
    private(set) var hasPendingCleanup = false
    private(set) var message: String?
    var selectedID: String?
    private(set) var authorizationCapability = GoogleCapability.readCalendar
    private(set) var authorizationOrigin = AuthorizationOrigin.accounts
    var onConnectionsChange: (() -> Void)?
    private let credentials: any CredentialStore
    private let client: any GoogleAuthorizing
    private var manager: ProviderConnectionManager?
    private var task: Task<Void, Never>?
    private var authorizationID: UUID?
    var onReturn: ((ProviderConnection?) async -> Void)?

    init(directory: URL, controlledTest: Bool) {
        let suffix = SHA256.hash(data: Data(directory.path.utf8)).map { String(format: "%02x", $0) }.joined()
        let keychain = KeychainCredentialStore(service: "com.karthiknadar.clove.providers." + suffix)
        #if DEBUG
        if controlledTest {
            let volatile = DevelopmentCredentialStore()
            credentials = volatile; client = DevelopmentGoogleClient()
        } else { credentials = keychain; client = GoogleOAuthClient(credentials: keychain) }
        #else
        credentials = keychain
        client = GoogleOAuthClient()
        configured = GoogleOAuthClient.bundledClient != nil
        #endif
    }

    func restore(_ saved: [ProviderConnection], from store: LocalStore) {
        manager = ProviderConnectionManager(store: store, credentials: credentials, client: client)
        connections = saved
        onConnectionsChange?()
    }

    func refreshConnections() async {
        guard let manager else { return }
        do {
            #if DEBUG
            configured = try await credentials.read(GoogleDesktopConfiguration.credentialReference) != nil
            if client is DevelopmentGoogleClient { configured = true }
            #endif
            hasPendingCleanup = try await manager.pendingCleanupCount() > 0
            if hasPendingCleanup {
                try await manager.cleanupCredentials()
                hasPendingCleanup = false
            }
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("--google-test-backend") {
                for email in ["one@example.test", "two@example.test"] {
                    let scopes = GoogleScopes.required.union(ProcessInfo.processInfo.arguments.contains("--google-fixture-readonly") ? [] : [GoogleScopes.meetCreation, GoogleScopes.ownedEvents])
                    let tokens = try await client.authorize(scopes: scopes, loginHint: nil)
                    let previous = connections.first { $0.email == email }
                    _ = try await manager.connect(tokens: tokens, replacing: previous?.id)
                    try await reload()
                }
            }
            #endif
            for connection in connections where connection.isActive {
                do { try await manager.check(connection.id) }
                catch { message = (error as? ProviderError ?? .offline).message }
            }
            try await reload()
        } catch { message = (error as? ProviderError ?? .storage).message }
    }

    #if DEBUG
    func importClient(from url: URL) async {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        do {
            let client = try GoogleDesktopConfiguration.parse(Data(contentsOf: url))
            try await credentials.save(JSONEncoder().encode(client), reference: GoogleDesktopConfiguration.credentialReference)
            configured = true; message = "Desktop client ready. You can connect Google now."
        } catch { message = (error as? ProviderError ?? .configuration).message }
    }
    #endif

    func prepareAuthorization(for account: ProviderConnection?, capability: GoogleCapability, from origin: AuthorizationOrigin) -> Bool {
        guard !busy, !isAuthorizing else { return false }
        selectedID = account?.id
        authorizationCapability = capability
        authorizationOrigin = origin
        message = nil
        return true
    }

    func authorize(replacing id: String? = nil, capability: GoogleCapability = .readCalendar) {
        guard !isAuthorizing, !busy, let manager else { return }
        authorizationCapability = capability
        let existing = connections.first { $0.id == id }
        let optionalScopes = Set([GoogleScopes.ownedEvents, GoogleScopes.meetCreation])
        let retained = optionalScopes.intersection(existing?.scopes ?? [])
        let scopes = GoogleScopes.required.union(retained).union(capability.scopes)
        let attempt = UUID(); authorizationID = attempt
        isAuthorizing = true; message = nil
        task = Task { [weak self] in
            guard let self else { return }
            defer { if authorizationID == attempt { isAuthorizing = false; authorizationID = nil } }
            do {
                let tokens = try await client.authorize(scopes: scopes, loginHint: existing?.email)
                try Task.checkCancellation()
                guard scopes.intersection(optionalScopes).isSubset(of: tokens.scopes) else {
                    throw ProviderError.missingPermission
                }
                let connection = try await manager.connect(tokens: tokens, replacing: id)
                try await reload()
                guard authorizationID == attempt else { return }
                message = "Google is connected. Granted capabilities have been checked."
                await onReturn?(connection)
            } catch {
                try? await reload()
                if authorizationID == attempt {
                    let safe = error as? ProviderError ?? (error is CancellationError ? .cancelled : .offline)
                    message = safe.message
                    await onReturn?(nil)
                }
            }
        }
    }

    func cancel() {
        authorizationID = nil; task?.cancel(); task = nil
        client.cancel(); isAuthorizing = false; message = ProviderError.cancelled.message
    }
    func check(_ id: String) { perform { try await $0.check(id) } }
    func select(_ calendarID: String, connectionID: String, selected: Bool) {
        perform { try await $0.selectCalendar(connectionID: connectionID, calendarID: calendarID, selected: selected) }
    }
    func disconnect(_ id: String, revoke: Bool, completion: @escaping @MainActor () -> Void) {
        perform({ try await $0.disconnect(id, revokeAtGoogle: revoke) }, completion: completion)
    }
    func retryCleanup() { perform { try await $0.cleanupCredentials() } }
    func reloadPresentation() async throws { try await reload(notify: false) }
    private func reload(notify: Bool = true) async throws {
        connections = try await manager?.connections() ?? []
        hasPendingCleanup = (try await manager?.pendingCleanupCount() ?? 0) > 0
        if notify { onConnectionsChange?() }
    }
    private func perform(_ operation: @escaping @Sendable (ProviderConnectionManager) async throws -> Void, completion: @escaping @MainActor () -> Void = {}) {
        guard !busy, !isAuthorizing, let manager else { return }
        busy = true; message = nil
        Task { [weak self] in
            guard let self else { return }; defer { busy = false }
            do { try await operation(manager); try await reload(); completion() }
            catch { message = (error as? ProviderError ?? .storage).message; try? await reload() }
        }
    }
    func makeGoogleService(store: LocalStore, client: any GoogleWorkspaceClient) -> GoogleWorkspaceService? {
        guard let manager else { return nil }
        return GoogleWorkspaceService(store: store, connections: manager, client: client)
    }
    #if DEBUG
    /// Forces the normal refresh path without exporting a credential or revoking access.
    /// Only the locally recorded expiry changes; Google still performs the token exchange.
    func verifyNativeRefresh(connectionID: String) async throws -> Bool {
        guard client is GoogleOAuthClient, !busy, !isAuthorizing, let manager,
              let connection = connections.first(where: { $0.id == connectionID && $0.isActive }),
              let original = try await credentials.read(connection.credentialReference) else { throw ProviderError.stale }
        let tokens = try JSONDecoder().decode(ProviderTokens.self, from: original)
        let expired = ProviderTokens(accessToken: tokens.accessToken, refreshToken: tokens.refreshToken,
                                     expiresAt: .distantPast, scopes: tokens.scopes)
        let expiredData = try JSONEncoder().encode(expired)
        try await credentials.save(expiredData, reference: connection.credentialReference)
        do {
            try await manager.check(connectionID)
            guard let data = try await credentials.read(connection.credentialReference) else { throw ProviderError.keychain }
            let refreshed = try JSONDecoder().decode(ProviderTokens.self, from: data)
            try await reload()
            return refreshed.expiresAt > Date().addingTimeInterval(60)
                && !refreshed.refreshToken.isEmpty && GoogleScopes.permitsRead(refreshed.scopes)
                && connections.contains { $0.id == connectionID && $0.health == .ready }
        } catch {
            // Restore only our own expiry marker, never overwrite a subsequently refreshed grant.
            if try await credentials.read(connection.credentialReference) == expiredData {
                try await credentials.save(original, reference: connection.credentialReference)
            }
            throw error
        }
    }
    #endif
    func stop() { cancel() }
}
