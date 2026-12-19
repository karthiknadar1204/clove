#if DEBUG
import EventKit
import Foundation

@MainActor
enum NativePermissionProbe {
    static func writeReadOnlyReport(session: ShellSession, to output: URL) {
        let report: [String: Any] = [
            "probe": "phase08-native-permission-diagnostics",
            "checked_at": Date().ISO8601Format(),
            "calendar": status(for: .event),
            "reminders": status(for: .reminder),
            "controlled_test": session.isControlledTest,
            "license_usable": session.license?.canUseApp == true,
            "license_fixture": session.license?.fixture == true,
            "license_unlocked_fixture": session.license?.unlockedFixture == true,
            "bundle_path": Bundle.main.bundleURL.path,
            "bundle_identifier": Bundle.main.bundleIdentifier ?? "missing",
            "calendar_usage_description_present": Bundle.main.object(forInfoDictionaryKey: "NSCalendarsFullAccessUsageDescription") is String,
            "reminders_usage_description_present": Bundle.main.object(forInfoDictionaryKey: "NSRemindersFullAccessUsageDescription") is String,
            "permission_requests_performed": false,
            "provider_mutations_performed": false,
            "private_contents_recorded": false,
            "credential_values_recorded": false
        ]
        do {
            let data = try JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted, .sortedKeys])
            try FileManager.default.createDirectory(at: output.deletingLastPathComponent(), withIntermediateDirectories: true)
            try data.write(to: output, options: .atomic)
        } catch {
            session.notice = "The permission diagnostics report could not be saved."
            session.showNotice = true
        }
    }

    private static func status(for entity: EKEntityType) -> [String: Any] {
        let value = EKEventStore.authorizationStatus(for: entity)
        let name: String
        switch value {
        case .notDetermined: name = "not_determined"
        case .restricted: name = "restricted"
        case .denied: name = "denied"
        case .fullAccess: name = "full_access"
        case .writeOnly: name = "write_only"
        @unknown default: name = "unknown"
        }
        return ["raw_value": value.rawValue, "name": name]
    }
}
#endif
