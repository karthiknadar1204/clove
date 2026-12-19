import AppKit
import Observation
import MorrowCore

/// Main-actor presentation for the single license owner. Dismissing a view never cancels a mutation.
@Observable
@MainActor
final class LicenseWorkspace {
    private(set) var snapshot = LicenseSnapshot()
    private(set) var busy = false
    private(set) var started = false
    var input = ""
    var recoveryConfirmed = false
    private(set) var message: String?
    private let manager: LicenseManager?
    let configuration: LicenseConfiguration?
    private var operation: Task<Void, Never>?
    var onChange: (() -> Void)?
    var onRequest: ((ScreenID) -> Void)?
    let fixture: Bool
    let unlockedFixture: Bool

    init() {
        configuration = try? LicenseConfiguration.morrowSandbox()
        #if DEBUG
        fixture = ProcessInfo.processInfo.arguments.contains("--license-test-backend")
        unlockedFixture = ProcessInfo.processInfo.arguments.contains("--license-unlocked-fixture")
        #else
        fixture = false; unlockedFixture = false
        #endif
        if let configuration {
            let credentials: any CredentialStore
            let service: any LicenseService
            #if DEBUG
            if fixture { credentials = DevelopmentCredentialStore(); service = DevelopmentLicenseClient(configuration: configuration) }
            else { credentials = KeychainCredentialStore(service: "com.karthiknadar.clove.license.test"); service = DodoLicenseClient() }
            #else
            credentials = KeychainCredentialStore(service: "com.karthiknadar.clove.license.test"); service = DodoLicenseClient()
            #endif
            manager = LicenseManager(configuration: configuration, credentials: credentials, service: service)
        } else { manager = nil }
    }
    var canUseApp: Bool {
        if unlockedFixture { return true }
        if snapshot.status == .offline { return (snapshot.offlineUntil ?? .distantPast) > .now }
        return snapshot.canUseApp
    }
    var repairScreen: ScreenID {
        switch snapshot.status {
        case .unlicensed: .purchase
        case .active: .licenseActive
        case .offline: canUseApp ? .offlineLicense : .licenseRecheckRequired
        case .invalid: snapshot.hasActivation ? .licenseRevoked : .licenseInvalid
        case .deviceLimit: .deviceLimit
        case .wrongProduct: .licenseInvalid
        default: .licenseRecheckRequired
        }
    }
    func start() async {
        guard !started else { return }
        started = true; busy = true
        defer { busy = false }
        guard let manager else { message = LicenseFailure.configuration.message; onChange?(); return }
        if unlockedFixture { onChange?(); return }
        snapshot = await manager.start()
        if snapshot.hasActivation { snapshot = await manager.validate() }
        onChange?()
    }
    func activate() {
        guard !busy, let manager else { return }
        let value = input; input = ""; message = nil; busy = true
        onRequest?(.licenseActivating)
        operation = Task { [self] in
            snapshot = await manager.activate(value)
            busy = false; onChange?(); onRequest?(repairScreen)
        }
    }
    func check() {
        guard !busy, let manager else { return }
        busy = true
        operation = Task { [self] in
            if snapshot.status == .storageUnavailable { snapshot = await manager.start() }
            snapshot = await manager.validate()
            busy = false; onChange?(); onRequest?(repairScreen)
        }
    }
    func refreshIfDue() async {
        guard !busy, started, !unlockedFixture, let manager else { return }
        busy = true; snapshot = await manager.validate(onlyIfDue: true); busy = false; onChange?()
    }
    func deactivate() {
        guard !busy, let manager else { return }
        busy = true
        operation = Task { [self] in
            snapshot = await manager.deactivate(); busy = false; onChange?(); onRequest?(repairScreen)
        }
    }
    func finishRecovery() {
        guard recoveryConfirmed, !busy, let manager else { return }
        busy = true; recoveryConfirmed = false
        operation = Task { [self] in
            snapshot = await manager.acknowledgeOperationRecovery(); busy = false; onChange?(); onRequest?(.licenseEntry)
        }
    }
    func checkout() {
        guard !busy, let configuration else { message = LicenseFailure.configuration.message; return }
        #if DEBUG
        if fixture { onRequest?(.checkoutPending); return }
        #endif
        if NSWorkspace.shared.open(configuration.checkoutURL) { onRequest?(.checkoutPending) }
        else { onRequest?(.checkoutFailed) }
    }
    func finishPendingOperation() async { await operation?.value }
}
