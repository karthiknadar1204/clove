import Foundation

public enum RedactedDiagnostics {
    public static func report(state: LocalState, permission: CalendarPermission, version: String, storageAvailable: Bool) -> String {
        let sources: [[String: String]] = state.snapshots.map {
            ["provider": $0.sourceID.hasPrefix("google/") ? "Google Calendar" : "EventKit",
             "calendar_count": String($0.calendars.count), "event_count": String($0.events.count),
             "last_local_read": $0.lastSuccess.ISO8601Format(), "error_category": RefreshFailure(rawValue: $0.failureCategory ?? "")?.rawValue ?? "none"]
        }
        let report: [String: Any] = ["app_version": version, "permission": permission.rawValue, "sources": sources, "failure_categories": state.failures.map { $0.category.rawValue }, "storage_available": storageAvailable]
        guard let data = try? JSONSerialization.data(withJSONObject: report, options: [.sortedKeys, .prettyPrinted]) else { return "Diagnostics unavailable" }
        return String(decoding: data, as: UTF8.self)
    }
}
