import Foundation
import Testing
@testable import MorrowCore

actor MemoryCredentials: CredentialStore {
    var items: [String: Data] = [:]
    var failing = false
    func fail(_ value: Bool) { failing = value }
    func read(_ reference: String) throws -> Data? { if failing { throw ProviderError.keychain }; return items[reference] }
    func save(_ data: Data, reference: String) throws { if failing { throw ProviderError.keychain }; items[reference] = data }
    func remove(_ reference: String) throws { if failing { throw ProviderError.keychain }; items[reference] = nil }
    func count() -> Int { items.count }
}

actor RefreshGate {
    private var pending: CheckedContinuation<Void, Never>?
    private var started: CheckedContinuation<Void, Never>?
    private var entered = false
    func wait() async {
        await withCheckedContinuation { continuation in pending = continuation; entered = true; started?.resume(); started = nil }
    }
    func waitUntilEntered() async { if !entered { await withCheckedContinuation { started = $0 } } }
    func release() { pending?.resume(); pending = nil }
}

actor ConnectionClient: GoogleConnectionClient {
    var failure: ProviderError?
    var refreshCalls = 0
    var revokeCalls = 0
    let gate: RefreshGate?
    init(gate: RefreshGate? = nil) { self.gate = gate }
    func fail(_ error: ProviderError?) { failure = error }
    func counts() -> (Int, Int) { (refreshCalls, revokeCalls) }
    func inspect(accessToken: String) throws -> ProviderProfile {
        if let failure { throw failure }
        let subject = accessToken.hasPrefix("b-") ? "b" : "a"
        return ProviderProfile(subject: subject, email: subject + "@example.test", calendars: [ProviderCalendar(id: "primary", name: "Work")])
    }
    func refresh(_ tokens: ProviderTokens) async throws -> ProviderTokens {
        refreshCalls += 1
        await gate?.wait()
        if let failure { throw failure }
        return ProviderTokens(accessToken: "a-rotated-access", refreshToken: "rotated-refresh-secret", expiresAt: .now.addingTimeInterval(3600), scopes: tokens.scopes)
    }
    func revoke(token: String) throws { if let failure { throw failure }; revokeCalls += 1 }
}

struct ProviderConnectionTests {
    private func tokens(_ subject: String = "a", expired: Bool = false, scopes: Set<String> = GoogleScopes.required) -> ProviderTokens {
        ProviderTokens(accessToken: subject + "-access-secret", refreshToken: subject + "-refresh-secret", expiresAt: .now.addingTimeInterval(expired ? -60 : 3600), scopes: scopes)
    }

    @Test func twoAccountsSurviveRestartWithoutMixingIdentitiesOrTokens() async throws {
        let fixture = try LocalFixture(); defer { fixture.cleanup() }
        let store = try await fixture.open(), vault = MemoryCredentials(), client = ConnectionClient()
        let manager = ProviderConnectionManager(store: store, credentials: vault, client: client)
        let first = try await manager.connect(tokens: tokens()), second = try await manager.connect(tokens: tokens("b"))
        #expect(first.subject != second.subject && first.credentialReference != second.credentialReference)
        let restarted = ProviderConnectionManager(store: try await fixture.open(), credentials: vault, client: client)
        try await restarted.check(first.id); try await restarted.check(second.id)
        #expect(try await restarted.connections().filter { $0.health == .ready }.count == 2)
    }

    @Test func wrongReconnectAccountAndDuplicateAreRejectedWithoutReplacingOriginalGrant() async throws {
        let fixture = try LocalFixture(); defer { fixture.cleanup() }
        let vault = MemoryCredentials(), manager = ProviderConnectionManager(store: try await fixture.open(), credentials: vault, client: ConnectionClient())
        let connection = try await manager.connect(tokens: tokens())
        await #expect(throws: ProviderError.wrongAccount) { try await manager.connect(tokens: tokens("b"), replacing: connection.id) }
        await #expect(throws: ProviderError.alreadyConnected) { try await manager.connect(tokens: tokens()) }
        #expect(try await manager.connections() == [connection])
        #expect(await vault.count() == 1)
    }

    @Test func partialConsentAndMissingRefreshNeverPersistAConnection() async throws {
        let fixture = try LocalFixture(); defer { fixture.cleanup() }
        let vault = MemoryCredentials(), manager = ProviderConnectionManager(store: try await fixture.open(), credentials: vault, client: ConnectionClient())
        await #expect(throws: ProviderError.missingPermission) { try await manager.connect(tokens: tokens(scopes: ["openid", "email"])) }
        let noRefresh = ProviderTokens(accessToken: "unused", refreshToken: "", expiresAt: .now, scopes: GoogleScopes.required)
        await #expect(throws: ProviderError.revoked) { try await manager.connect(tokens: noRefresh) }
        #expect(try await manager.connections().isEmpty)
        #expect(await vault.count() == 0)
    }

    @Test func reconnectReplacesOnlyItsCredentialAndPreservesCalendarSelection() async throws {
        let fixture = try LocalFixture(); defer { fixture.cleanup() }
        let vault = MemoryCredentials(), manager = ProviderConnectionManager(store: try await fixture.open(), credentials: vault, client: ConnectionClient())
        let connection = try await manager.connect(tokens: tokens())
        try await manager.selectCalendar(connectionID: connection.id, calendarID: "primary", selected: false)
        let updated = try await manager.connect(tokens: tokens(), replacing: connection.id)
        #expect(updated.id == connection.id && updated.selectedCalendarIDs.isEmpty)
        #expect(try await vault.read(connection.credentialReference) == nil)
        #expect(try await vault.read(updated.credentialReference) != nil)
    }

    @Test func localDisconnectPreservesOtherAccountsRoomsDraftsAndLastGoodCache() async throws {
        let fixture = try LocalFixture(); defer { fixture.cleanup() }
        let store = try await fixture.open(), vault = MemoryCredentials(), client = ConnectionClient()
        let manager = ProviderConnectionManager(store: store, credentials: vault, client: client)
        let a = try await manager.connect(tokens: tokens()), b = try await manager.connect(tokens: tokens("b"))
        try await store.saveRoom(SavedRoom(name: "Saved room", link: MeetingURL("https://meet.google.com/kept")))
        var draft = MeetingDraft(); draft.title = "Kept draft"; try await store.saveMeetingDraft(draft)
        try await store.apply(LocalFixture.snapshot(), generation: await store.beginRefresh())
        let before = try await store.state()
        try await manager.disconnect(a.id, revokeAtGoogle: false)
        let after = try await store.state()
        #expect(after.snapshots == before.snapshots && after.rooms == before.rooms && after.hidden == before.hidden && after.localLinks == before.localLinks)
        #expect(try await store.meetingDraft()?.title == "Kept draft")
        #expect(try await manager.connections().first { $0.id == a.id }?.health == .disconnected)
        #expect(try await manager.connections().first { $0.id == b.id }?.health == .ready)
        #expect(try await vault.read(a.credentialReference) == nil)
        #expect(try await vault.read(b.credentialReference) != nil)
        #expect(await client.counts().1 == 0)
    }

    @Test func upstreamRevocationIsExplicitAndFailureKeepsLocalGrantForRetry() async throws {
        let fixture = try LocalFixture(); defer { fixture.cleanup() }
        let vault = MemoryCredentials(), client = ConnectionClient()
        let manager = ProviderConnectionManager(store: try await fixture.open(), credentials: vault, client: client)
        let connection = try await manager.connect(tokens: tokens())
        await client.fail(.offline)
        await #expect(throws: ProviderError.offline) { try await manager.disconnect(connection.id, revokeAtGoogle: true) }
        #expect(try await manager.connections().first?.isActive == true)
        #expect(try await vault.read(connection.credentialReference) != nil)
        await client.fail(nil)
        try await manager.disconnect(connection.id, revokeAtGoogle: true)
        #expect(await client.counts().1 == 1)
        #expect(try await vault.read(connection.credentialReference) == nil)
    }

    @Test(arguments: [ProviderError.revoked, .missingPermission, .offline, .keychain])
    func failedChecksKeepTheGrantAndLastSuccessfulMetadata(error: ProviderError) async throws {
        let fixture = try LocalFixture(); defer { fixture.cleanup() }
        let vault = MemoryCredentials(), client = ConnectionClient()
        let manager = ProviderConnectionManager(store: try await fixture.open(), credentials: vault, client: client)
        let connection = try await manager.connect(tokens: tokens())
        await client.fail(error)
        await #expect(throws: error) { try await manager.check(connection.id) }
        let updated = try #require(try await manager.connections().first)
        #expect(updated.health != .ready)
        #expect(updated.calendars == connection.calendars && updated.lastChecked == connection.lastChecked)
        #expect(try await vault.read(connection.credentialReference) != nil)
    }

    @Test func lockedKeychainFailsClosedWithoutSavingMetadataOrDeletingCredentials() async throws {
        let fixture = try LocalFixture(); defer { fixture.cleanup() }
        let vault = MemoryCredentials(), manager = ProviderConnectionManager(store: try await fixture.open(), credentials: vault, client: ConnectionClient())
        await vault.fail(true)
        await #expect(throws: ProviderError.keychain) { try await manager.connect(tokens: tokens()) }
        #expect(try await manager.connections().isEmpty)
    }

    @Test func simultaneousExpiredChecksUseOneRefreshAndPersistTheRotatedPairTogether() async throws {
        let fixture = try LocalFixture(); defer { fixture.cleanup() }
        let gate = RefreshGate(), vault = MemoryCredentials(), client = ConnectionClient(gate: gate)
        let manager = ProviderConnectionManager(store: try await fixture.open(), credentials: vault, client: client)
        let connection = try await manager.connect(tokens: tokens(expired: true))
        let first = Task { try await manager.check(connection.id) }
        await gate.waitUntilEntered()
        let second = Task { try await manager.check(connection.id) }
        await gate.release(); try await first.value; try await second.value
        #expect(await client.counts().0 == 1)
        let data = try #require(try await vault.read(connection.credentialReference))
        let rotated = try JSONDecoder().decode(ProviderTokens.self, from: data)
        #expect(rotated.accessToken == "a-rotated-access" && rotated.refreshToken == "rotated-refresh-secret")
    }

    @Test func lateRefreshCannotResurrectDisconnectedCredentials() async throws {
        let fixture = try LocalFixture(); defer { fixture.cleanup() }
        let gate = RefreshGate(), vault = MemoryCredentials(), client = ConnectionClient(gate: gate)
        let manager = ProviderConnectionManager(store: try await fixture.open(), credentials: vault, client: client)
        let connection = try await manager.connect(tokens: tokens(expired: true))
        let check = Task { try await manager.check(connection.id) }
        await gate.waitUntilEntered()
        try await manager.disconnect(connection.id, revokeAtGoogle: false)
        await gate.release()
        await #expect(throws: ProviderError.stale) { try await check.value }
        #expect(try await manager.connections().first?.health == .disconnected)
        #expect(await vault.count() == 0)
    }

    @Test func metadataCompareAndSwapRejectsLateOverwrite() async throws {
        let fixture = try LocalFixture(); defer { fixture.cleanup() }
        let store = try await fixture.open(), manager = ProviderConnectionManager(store: store, credentials: MemoryCredentials(), client: ConnectionClient())
        let connection = try await manager.connect(tokens: tokens())
        try await manager.selectCalendar(connectionID: connection.id, calendarID: "primary", selected: false)
        await #expect(throws: ProviderError.stale) { try await store.updateProviderConnection(connection, expected: connection) }
        #expect(try await manager.connections().first?.selectedCalendarIDs.isEmpty == true)
    }

    @Test func tokensNeverEnterSQLiteOrSafeDescriptions() async throws {
        let fixture = try LocalFixture(); defer { fixture.cleanup() }
        let manager = ProviderConnectionManager(store: try await fixture.open(), credentials: MemoryCredentials(), client: ConnectionClient())
        _ = try await manager.connect(tokens: tokens())
        for url in try FileManager.default.contentsOfDirectory(at: fixture.directory, includingPropertiesForKeys: nil) {
            let bytes = try Data(contentsOf: url)
            #expect(bytes.range(of: Data("a-access-secret".utf8)) == nil)
            #expect(bytes.range(of: Data("a-refresh-secret".utf8)) == nil)
        }
        #expect(!String(reflecting: tokens()).contains("a-access-secret"))
    }

    @Test func cancelledAuthorizationCannotCommit() async throws {
        let fixture = try LocalFixture(); defer { fixture.cleanup() }
        let vault = MemoryCredentials(), manager = ProviderConnectionManager(store: try await fixture.open(), credentials: vault, client: ConnectionClient())
        let task = Task { withUnsafeCurrentTask { $0?.cancel() }; return try await manager.connect(tokens: tokens()) }
        await #expect(throws: CancellationError.self) { try await task.value }
        #expect(try await manager.connections().isEmpty)
        #expect(await vault.count() == 0)
    }

    @Test func interruptedCredentialRemovalIsQueuedAndRetriedAfterRestart() async throws {
        let fixture = try LocalFixture(); defer { fixture.cleanup() }
        let store = try await fixture.open(), vault = MemoryCredentials(), client = ConnectionClient()
        let manager = ProviderConnectionManager(store: store, credentials: vault, client: client)
        let connection = try await manager.connect(tokens: tokens())
        await vault.fail(true)
        await #expect(throws: ProviderError.keychain) { try await manager.disconnect(connection.id, revokeAtGoogle: false) }
        #expect(try await manager.connections().first?.health == .disconnected)
        #expect(try await manager.pendingCleanupCount() == 1)
        await vault.fail(false)
        let reopened = ProviderConnectionManager(store: try await fixture.open(), credentials: vault, client: client)
        try await reopened.cleanupCredentials()
        #expect(try await vault.read(connection.credentialReference) == nil)
        #expect(try await reopened.pendingCleanupCount() == 0)
    }

    @Test func lateRefreshCannotReplaceANewerReconnectGrant() async throws {
        let fixture = try LocalFixture(); defer { fixture.cleanup() }
        let gate = RefreshGate(), vault = MemoryCredentials(), client = ConnectionClient(gate: gate)
        let manager = ProviderConnectionManager(store: try await fixture.open(), credentials: vault, client: client)
        let old = try await manager.connect(tokens: tokens(expired: true))
        let check = Task { try await manager.check(old.id) }
        await gate.waitUntilEntered()
        let latest = try await manager.connect(tokens: tokens(), replacing: old.id)
        await gate.release()
        await #expect(throws: ProviderError.stale) { try await check.value }
        #expect(try await manager.connections().first?.credentialReference == latest.credentialReference)
        #expect(try await vault.read(old.credentialReference) == nil)
        #expect(await vault.count() == 1)
    }
}
