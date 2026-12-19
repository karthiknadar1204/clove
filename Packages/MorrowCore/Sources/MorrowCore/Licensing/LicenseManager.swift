import Foundation

/// Owns durable license operations. Failed mutations are never automatically repeated.
public actor LicenseManager {
    private let configuration: LicenseConfiguration
    private let credentials: any CredentialStore
    private let service: any LicenseService
    private let clock: @Sendable () -> LicenseClockSample
    private let reference = "license-journal-v1"
    private var journal: LicenseJournal?
    private var loaded = false
    private var busy = false
    private var lastAttemptUptime: TimeInterval?
    private var snapshot = LicenseSnapshot()

    public init(configuration: LicenseConfiguration, credentials: any CredentialStore, service: any LicenseService,
                clock: @escaping @Sendable () -> LicenseClockSample = { LicenseClockSample(wall: .now, uptime: ProcessInfo.processInfo.systemUptime) }) {
        self.configuration = configuration; self.credentials = credentials; self.service = service; self.clock = clock
    }
    public func current() -> LicenseSnapshot { snapshot }

    /// Loads Keychain state without starting a new activation.
    public func start() async -> LicenseSnapshot {
        guard !busy, !loaded else { return snapshot }
        busy = true; defer { busy = false }
        do {
            if let data = try await credentials.read(reference) { journal = try JSONDecoder().decode(LicenseJournal.self, from: data) }
            loaded = true
            switch journal {
            case nil: snapshot = LicenseSnapshot()
            case .activating: present(.activationUnknown)
            case .grant(let grant, let state):
                guard configuration.accepts(grant) else { present(.wrongProduct); return snapshot }
                if state == .invalid { present(.invalidKey) }
                else if state == .deactivating { present(.deactivationUnknown) }
                else { present(.verificationRequired) }
            }
        } catch { present(storageFailure(error)) }
        return snapshot
    }

    /// Persists an activation intent before sending one explicit mutation.
    public func activate(_ input: String, installationName: String = "Morrow Mac") async -> LicenseSnapshot {
        guard !busy, loaded else { return snapshot }
        busy = true; defer { busy = false }
        do {
            let key = try LicenseKey(input)
            switch journal {
            case .activating: present(.activationUnknown); return snapshot
            case .grant(let grant, let state):
                guard grant.key == key else { present(.mustDeactivateExisting); return snapshot }
                if state == .deactivating { present(.deactivationUnknown); return snapshot }
                return await validateStoredGrant(grant, previous: state)
            case nil: break
            }
            let name = String(installationName.trimmingCharacters(in: .whitespacesAndNewlines).prefix(80))
            guard !name.isEmpty else { throw LicenseFailure.invalidKey }
            try await persist(.activating(key: key, name: name, configuration: configuration))
            let activation: LicenseActivation
            do { activation = try await service.activate(key, name: name) }
            catch {
                let failure = error as? LicenseFailure ?? .unavailable
                if [.invalidKey, .deviceLimit].contains(failure) {
                    try await clear(); present(failure)
                } else { present(.activationUnknown) }
                return snapshot
            }
            let binding = configuration.binding(for: activation)
            let grant = LicenseGrant(key: key, activation: activation, configuration: binding ?? configuration, lastSuccess: nil, observed: clock())
            guard binding != nil else {
                try await persist(.grant(grant, .wrongProduct))
                do { try await service.deactivate(key, instanceID: activation.instanceID); try await clear() }
                catch { }
                present(.wrongProduct); return snapshot
            }
            try await persist(.grant(grant, .needsValidation))
            return await validateStoredGrant(grant, previous: .needsValidation)
        } catch { present((error as? LicenseFailure) ?? storageFailure(error)) }
        return snapshot
    }

    /// Rechecks an existing instance. It never calls the activation endpoint.
    public func validate(onlyIfDue: Bool = false) async -> LicenseSnapshot {
        guard !busy, loaded else { return snapshot }
        guard case .grant(let grant, let state) = journal else { return snapshot }
        let now = clock()
        let unsafeClock = now.hasRollback(since: grant.observed)
        let offlineExpired = snapshot.status == .offline && (grant.lastSuccess.map { now.wall.timeIntervalSince($0) >= LicenseConfiguration.offlineGrace } ?? true)
        if onlyIfDue, !unsafeClock, !offlineExpired, let lastAttemptUptime,
           now.uptime >= lastAttemptUptime, now.uptime - lastAttemptUptime < LicenseConfiguration.validationInterval { return snapshot }
        busy = true; defer { busy = false }
        return await validateStoredGrant(grant, previous: state)
    }

    private func validateStoredGrant(_ grant: LicenseGrant, previous: LicenseJournal.State) async -> LicenseSnapshot {
        guard configuration.accepts(grant) else { present(.wrongProduct); return snapshot }
        let now = clock(); lastAttemptUptime = now.uptime
        do {
            // A crash or failed invalidation write cannot restore an older offline grant.
            try await persist(.grant(grant, previous == .deactivating ? .deactivating : .checking))
            let valid: Bool
            do { valid = try await service.validate(grant.key, instanceID: grant.activation.instanceID) }
            catch {
                let failure = error as? LicenseFailure ?? .unavailable
                let rollback = now.hasRollback(since: grant.observed)
                if failure == .network, previous == .verified, !rollback, let last = grant.lastSuccess,
                   now.wall >= last, now.wall.timeIntervalSince(last) < LicenseConfiguration.offlineGrace {
                    var offline = grant; offline.observed = now
                    try await persist(.grant(offline, .verified))
                    show(offline, status: .offline, failure: .network)
                } else {
                    let state: LicenseJournal.State = previous == .deactivating ? .deactivating : failure == .invalidKey ? .invalid : .needsValidation
                    try await persist(.grant(grant, state))
                    present(previous == .deactivating ? .deactivationUnknown : rollback ? .clockRollback : failure == .network ? .verificationRequired : failure)
                }
                return snapshot
            }
            if valid {
                var verified = grant; verified.lastSuccess = now.wall; verified.observed = now
                try await persist(.grant(verified, .verified)); show(verified, status: .active)
            } else if previous == .deactivating {
                // Invalid can mean a disabled key with an occupied slot, not confirmed deactivation.
                try await persist(.grant(grant, .deactivating)); present(.deactivationUnknown)
            } else {
                try await persist(.grant(grant, .invalid)); present(.invalidKey)
            }
        } catch { present(storageFailure(error)) }
        return snapshot
    }

    /// Keeps the instance available until Dodo confirms deactivation.
    public func deactivate() async -> LicenseSnapshot {
        guard !busy, loaded, case .grant(let grant, let state) = journal else { return snapshot }
        guard state != .deactivating else { present(.deactivationUnknown); return snapshot }
        busy = true; defer { busy = false }
        do {
            try await persist(.grant(grant, .deactivating))
            do { try await service.deactivate(grant.key, instanceID: grant.activation.instanceID) }
            catch { present(.deactivationUnknown); return snapshot }
            try await clear(); snapshot = LicenseSnapshot()
        } catch { present(storageFailure(error)) }
        return snapshot
    }

    /// Clears an uncertain operation only after the user confirms merchant recovery.
    public func acknowledgeOperationRecovery() async -> LicenseSnapshot {
        guard !busy else { return snapshot }
        switch journal {
        case .activating, .grant(_, .deactivating): break
        default: return snapshot
        }
        busy = true; defer { busy = false }
        do { try await clear(); snapshot = LicenseSnapshot() }
        catch { present(storageFailure(error)) }
        return snapshot
    }

    private func persist(_ value: LicenseJournal) async throws {
        journal = value
        do { try await credentials.save(JSONEncoder().encode(value), reference: reference) }
        catch { throw storageFailure(error) }
    }
    private func clear() async throws {
        do { try await credentials.remove(reference); journal = nil }
        catch { throw storageFailure(error) }
    }
    private func storageFailure(_ error: any Error) -> LicenseFailure {
        if let failure = error as? LicenseFailure { return failure }
        return (error as? ProviderError) == .signing ? .signing : .storage
    }
    private func show(_ grant: LicenseGrant, status: LicenseSnapshot.Status, failure: LicenseFailure? = nil) {
        snapshot = LicenseSnapshot(status: status, maskedKey: grant.key.masked, lastValidatedAt: grant.lastSuccess,
                                   offlineUntil: grant.lastSuccess?.addingTimeInterval(LicenseConfiguration.offlineGrace), hasActivation: true, failure: failure)
    }
    private func present(_ failure: LicenseFailure) {
        let status: LicenseSnapshot.Status
        switch failure {
        case .invalidKey: status = .invalid
        case .wrongProduct: status = .wrongProduct
        case .deviceLimit: status = .deviceLimit
        case .activationUnknown: status = .activationUnknown
        case .deactivationUnknown: status = .deactivationUnknown
        case .storage, .signing: status = .storageUnavailable
        default: status = .recheck
        }
        if case .grant(let grant, _) = journal { show(grant, status: status, failure: failure) }
        else { snapshot = LicenseSnapshot(status: status, failure: failure) }
    }
}
