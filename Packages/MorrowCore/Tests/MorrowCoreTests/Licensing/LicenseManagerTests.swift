import Foundation
import Testing
import os
@testable import MorrowCore

private actor LicenseTestStore: CredentialStore {
    var data: Data?
    var fail = false
    var writes = 0
    var failAtWrite: Int?
    func failOnWrite(_ number: Int) { failAtWrite = number }
    func setFailure(_ value: Bool) { fail = value }
    func read(_ reference: String) throws -> Data? { if fail { throw ProviderError.signing }; return data }
    func save(_ data: Data, reference: String) throws { writes += 1; if fail || writes == failAtWrite { throw ProviderError.signing }; self.data = data }
    func remove(_ reference: String) throws { if fail { throw ProviderError.signing }; data = nil }
}
private actor LicenseTestService: LicenseService {
    var activation = LicenseActivation(businessID: "bus_test", productID: "pdt_test", licenseID: "lic_test", instanceID: "lki_test")
    var activationFailure: LicenseFailure?
    var validationFailure: LicenseFailure?
    var deactivationFailure: LicenseFailure?
    var valid = true
    var activations = 0
    var validations = 0
    var deactivations = 0
    func setActivationFailure(_ value: LicenseFailure?) { activationFailure = value }
    func setValidationFailure(_ value: LicenseFailure?) { validationFailure = value }
    func setDeactivationFailure(_ value: LicenseFailure?) { deactivationFailure = value }
    func setValid(_ value: Bool) { valid = value }
    func setActivation(_ value: LicenseActivation) { activation = value }
    func activate(_ key: LicenseKey, name: String) async throws -> LicenseActivation {
        activations += 1
        await Task.yield()
        if let activationFailure { throw activationFailure }; return activation
    }
    func validate(_ key: LicenseKey, instanceID: String) throws -> Bool { validations += 1; if let validationFailure { throw validationFailure }; return valid }
    func deactivate(_ key: LicenseKey, instanceID: String) throws { deactivations += 1; if let deactivationFailure { throw deactivationFailure } }
}
private let licenseTestDate = Date(timeIntervalSince1970: 1_800_000_000)
private func makeManager(_ store: LicenseTestStore, _ service: LicenseTestService, days: Double = 0, uptime: Double? = nil) throws -> LicenseManager {
    let sample = LicenseClockSample(wall: licenseTestDate.addingTimeInterval(days * 86400), uptime: uptime ?? (100 + max(0, days) * 86400))
    return LicenseManager(configuration: try LicenseConfiguration(businessID: "bus_test", productID: "pdt_test"), credentials: store, service: service, clock: { sample })
}

private final class LicenseTestClock: Sendable {
    private let sample = OSAllocatedUnfairLock(initialState: LicenseClockSample(wall: licenseTestDate, uptime: 100))
    func read() -> LicenseClockSample { sample.withLock { $0 } }
    func set(days: Double, uptime: Double) { sample.withLock { $0 = LicenseClockSample(wall: licenseTestDate.addingTimeInterval(days * 86400), uptime: uptime) } }
}

struct LicenseManagerTests {
    @Test func restartAndRestoreValidateTheSameInstanceWithoutActivation() async throws {
        let store = LicenseTestStore(), service = LicenseTestService()
        let first = try makeManager(store, service); _ = await first.start()
        #expect(await first.activate("test-key").canUseApp)
        for _ in 0..<3 {
            let reopened = try makeManager(store, service); _ = await reopened.start()
            #expect(await reopened.validate().canUseApp)
            #expect(await reopened.activate("test-key").canUseApp)
        }
        #expect(await service.activations == 1)
        #expect(await service.validations == 7)
    }
    @Test(arguments: [LicenseFailure.invalidKey, .deviceLimit])
    func knownActivationFailuresAllowCorrection(_ failure: LicenseFailure) async throws {
        let store = LicenseTestStore(), service = LicenseTestService(); await service.setActivationFailure(failure)
        let manager = try makeManager(store, service); _ = await manager.start()
        #expect(await manager.activate("test-key").failure == failure)
        #expect(await store.data == nil)
    }
    @Test func activationTimeoutDoesNotConsumeAnotherSlotOnRetryOrRestart() async throws {
        let store = LicenseTestStore(), service = LicenseTestService(); await service.setActivationFailure(.network)
        let first = try makeManager(store, service); _ = await first.start()
        #expect(await first.activate("test-key").status == .activationUnknown)
        _ = await first.activate("test-key")
        let next = try makeManager(store, service)
        #expect(await next.start().status == .activationUnknown)
        _ = await next.activate("test-key")
        #expect(await service.activations == 1)
        _ = await next.acknowledgeOperationRecovery()
        #expect(await store.data == nil)
    }
    @Test(arguments: ["other-business", "other-product"])
    func foreignKeysNeverUnlockAndTheirNewSlotIsReleased(_ kind: String) async throws {
        let store = LicenseTestStore(), service = LicenseTestService()
        await service.setActivation(LicenseActivation(businessID: kind == "other-business" ? "other" : "bus_test", productID: kind == "other-product" ? "other" : "pdt_test", licenseID: "lic", instanceID: "instance"))
        let manager = try makeManager(store, service); _ = await manager.start()
        #expect(await manager.activate("test-key").status == .wrongProduct)
        #expect(await service.validations == 0)
        #expect(await service.deactivations == 1)
        #expect(await store.data == nil)
    }
    @Test func signingFailureStopsBeforeAnyActivationRequest() async throws {
        let store = LicenseTestStore(), service = LicenseTestService(); await store.setFailure(true)
        let manager = try makeManager(store, service)
        #expect(await manager.start().failure == .signing)
        _ = await manager.activate("test-key")
        #expect(await service.activations == 0)
    }
    @Test func writeFailureStopsBeforeAnyActivationRequest() async throws {
        let store = LicenseTestStore(), service = LicenseTestService()
        let manager = try makeManager(store, service); _ = await manager.start(); await store.setFailure(true)
        #expect(await manager.activate("test-key").failure == .signing)
        #expect(await service.activations == 0)
    }
    @Test(arguments: [0.5, 29.999, 30, 31])
    func offlineGraceHasAFixedThirtyDayDeadline(_ days: Double) async throws {
        let store = LicenseTestStore(), service = LicenseTestService()
        let manager = try makeManager(store, service); _ = await manager.start(); _ = await manager.activate("test-key")
        await service.setValidationFailure(.network)
        let reopened = try makeManager(store, service, days: days); _ = await reopened.start()
        let result = await reopened.validate()
        #expect(result.canUseApp == (days < 30))
        #expect(result.lastValidatedAt == licenseTestDate)
    }
    @Test func firstActivationOfflineNeverUnlocks() async throws {
        let store = LicenseTestStore(), service = LicenseTestService(); await service.setValidationFailure(.network)
        let manager = try makeManager(store, service); _ = await manager.start()
        #expect(!(await manager.activate("test-key").canUseApp))
    }
    @Test func failuresNeverExtendGraceAndClockRollbackRequiresOnline() async throws {
        let store = LicenseTestStore(), service = LicenseTestService()
        let manager = try makeManager(store, service); _ = await manager.start(); _ = await manager.activate("test-key")
        await service.setValidationFailure(.network)
        let day20 = try makeManager(store, service, days: 20); _ = await day20.start()
        #expect(await day20.validate().status == .offline)
        let rollback = try makeManager(store, service, days: 19); _ = await rollback.start()
        #expect(await rollback.validate().failure == .clockRollback)
        let day31 = try makeManager(store, service, days: 31); _ = await day31.start()
        #expect(!(await day31.validate().canUseApp))
    }
    @Test func explicitInvalidDisablesAccessAcrossOfflineRestart() async throws {
        let store = LicenseTestStore(), service = LicenseTestService()
        let manager = try makeManager(store, service); _ = await manager.start(); _ = await manager.activate("test-key")
        await service.setValid(false)
        #expect(await manager.validate().status == .invalid)
        await service.setValidationFailure(.network)
        let next = try makeManager(store, service, days: 1); _ = await next.start()
        #expect(!(await next.validate().canUseApp))
    }
    @Test func serverAndMalformedErrorsDoNotGetOfflineGrace() async throws {
        for failure in [LicenseFailure.unavailable, .malformedResponse, .invalidKey] {
            let store = LicenseTestStore(), service = LicenseTestService()
            let manager = try makeManager(store, service); _ = await manager.start(); _ = await manager.activate("test-key")
            await service.setValidationFailure(failure)
            #expect(!(await manager.validate().canUseApp))
        }
    }
    @Test func deactivationTimeoutRetainsInstanceAndNeverBlindlyRetries() async throws {
        let store = LicenseTestStore(), service = LicenseTestService()
        let manager = try makeManager(store, service); _ = await manager.start(); _ = await manager.activate("test-key")
        await service.setDeactivationFailure(.network)
        #expect(await manager.deactivate().status == .deactivationUnknown)
        _ = await manager.deactivate()
        #expect(await service.deactivations == 1)
        #expect(await store.data != nil)
        let next = try makeManager(store, service); _ = await next.start()
        await service.setValid(false)
        #expect(await next.validate().status == .deactivationUnknown)
        #expect(await store.data != nil)
        #expect(await next.acknowledgeOperationRecovery().status == .unlicensed)
        #expect(await store.data == nil)
    }
    @Test func confirmedDeactivationClearsOnlyTheLicenseJournal() async throws {
        let store = LicenseTestStore(), service = LicenseTestService()
        let manager = try makeManager(store, service); _ = await manager.start(); _ = await manager.activate("test-key")
        #expect(await manager.deactivate().status == .unlicensed)
        #expect(await store.data == nil)
        #expect(await service.deactivations == 1)
    }
    @Test func concurrentDoubleActivationSendsOneMutation() async throws {
        let store = LicenseTestStore(), service = LicenseTestService()
        let manager = try makeManager(store, service); _ = await manager.start()
        async let a = manager.activate("test-key")
        async let b = manager.activate("test-key")
        _ = await (a,b)
        #expect(await service.activations == 1)
    }
    @Test func failedInvalidationWriteCannotResurrectAnOlderOfflineGrant() async throws {
        let store = LicenseTestStore(), service = LicenseTestService()
        let manager = try makeManager(store, service); _ = await manager.start(); _ = await manager.activate("test-key")
        await store.failOnWrite(6); await service.setValid(false)
        #expect(await manager.validate().status == .storageUnavailable)
        await service.setValidationFailure(.network)
        let reopened = try makeManager(store, service, days: 1); _ = await reopened.start()
        #expect(!(await reopened.validate().canUseApp))
    }
    @Test func missingLocalDataRestoresThroughExplicitActivation() async throws {
        let service = LicenseTestService(), firstStore = LicenseTestStore()
        let original = try makeManager(firstStore, service); _ = await original.start(); _ = await original.activate("test-key")
        let reinstalled = try makeManager(LicenseTestStore(), service)
        #expect(!(await reinstalled.start().canUseApp))
        #expect(await reinstalled.activate("test-key").canUseApp)
        #expect(await service.activations == 2)
    }
    @Test func differentKeyDoesNotDiscardAnExistingActivation() async throws {
        let store = LicenseTestStore(), service = LicenseTestService()
        let manager = try makeManager(store, service); _ = await manager.start(); _ = await manager.activate("test-key")
        #expect(await manager.activate("other-key").failure == .mustDeactivateExisting)
        #expect(await service.activations == 1)
        #expect(await manager.validate().canUseApp)
    }
    @Test func periodicCheckWaitsSixHoursButNeverHidesRollbackOrExpiredGrace() async throws {
        let store = LicenseTestStore(), service = LicenseTestService(), clock = LicenseTestClock()
        let manager = LicenseManager(configuration: try LicenseConfiguration(businessID: "bus_test", productID: "pdt_test"), credentials: store, service: service, clock: { clock.read() })
        _ = await manager.start(); _ = await manager.activate("test-key")
        clock.set(days: 1.0/24, uptime: 3700)
        _ = await manager.validate(onlyIfDue: true)
        #expect(await service.validations == 1)
        clock.set(days: 6.0/24, uptime: 21700)
        _ = await manager.validate(onlyIfDue: true)
        #expect(await service.validations == 2)
        await service.setValidationFailure(.network)
        clock.set(days: 29, uptime: 100 + 29 * 86400)
        #expect(await manager.validate().status == .offline)
        clock.set(days: 31, uptime: 100 + 29 * 86400 + 3600)
        #expect(!(await manager.validate(onlyIfDue: true).canUseApp))
    }
    @Test func rollbackBypassesPeriodicThrottlingAndRequiresOnlineCheck() async throws {
        let store = LicenseTestStore(), service = LicenseTestService(), clock = LicenseTestClock()
        let manager = LicenseManager(configuration: try LicenseConfiguration(businessID: "bus_test", productID: "pdt_test"), credentials: store, service: service, clock: { clock.read() })
        _ = await manager.start(); _ = await manager.activate("test-key")
        await service.setValidationFailure(.network)
        clock.set(days: -1, uptime: 200)
        #expect(await manager.validate(onlyIfDue: true).failure == .clockRollback)
        #expect(await service.validations == 2)
    }
    @Test func keyAndErrorDescriptionsAreRedacted() throws {
        let key = try LicenseKey("fictional-secret-license")
        #expect(!String(reflecting: key).contains("fictional-secret-license"))
        #expect(throws: LicenseFailure.invalidKey) { try LicenseKey("contains space") }
        #expect(throws: LicenseFailure.configuration) { try LicenseConfiguration(businessID: "bus", productID: "pdt", environment: "live_mode") }
    }
}
