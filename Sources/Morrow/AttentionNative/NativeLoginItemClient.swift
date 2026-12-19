import Foundation
import ServiceManagement

enum NativeLoginItemStatus: String, Equatable, Sendable {
    case notRegistered, enabled, requiresApproval, notFound, unknown
    var isEnabled: Bool { self == .enabled }
    var needsApproval: Bool { self == .requiresApproval }
}

@MainActor
protocol LoginItemClient: AnyObject {
    func status() -> NativeLoginItemStatus
    func setEnabled(_ enabled: Bool) async throws -> NativeLoginItemStatus
    func openSettings()
}

@MainActor
final class NativeLoginItemClient: LoginItemClient {
    private let service = SMAppService.mainApp
    func status() -> NativeLoginItemStatus {
        switch service.status {
        case .notRegistered: .notRegistered
        case .enabled: .enabled
        case .requiresApproval: .requiresApproval
        case .notFound: .notFound
        @unknown default: .unknown
        }
    }
    func setEnabled(_ enabled: Bool) async throws -> NativeLoginItemStatus {
        if enabled {
            if ![.enabled, .requiresApproval].contains(status()) { try service.register() }
        } else if status() != .notRegistered { try await service.unregister() }
        let result = status()
        if enabled && result.needsApproval { openSettings() }
        return result
    }
    func openSettings() { SMAppService.openSystemSettingsLoginItems() }
}

#if DEBUG
@MainActor
final class ControlledLoginItemClient: LoginItemClient {
    var value: NativeLoginItemStatus
    var registrationResult: NativeLoginItemStatus
    private(set) var changes: [Bool] = []
    private(set) var settingsOpened = false
    init(status: NativeLoginItemStatus = .notRegistered, registrationResult: NativeLoginItemStatus = .enabled) {
        value = status; self.registrationResult = registrationResult
    }
    func status() -> NativeLoginItemStatus { value }
    func setEnabled(_ enabled: Bool) async throws -> NativeLoginItemStatus {
        changes.append(enabled); value = enabled ? registrationResult : .notRegistered
        if enabled && value.needsApproval { openSettings() }
        return value
    }
    func openSettings() { settingsOpened = true }
}
#endif
