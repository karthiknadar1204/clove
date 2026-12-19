#if DEBUG
import Foundation

@MainActor
enum NativeEventKitProbe {
    static func writeReadOnlyReport(session: ShellSession, to destination: URL) -> Bool {
        guard let workspace = session.local else { return false }
        let prefix = session.isControlledTest ? "controlled/" : "eventkit/"
        let snapshots = workspace.readableState.snapshots.filter { $0.sourceID.hasPrefix(prefix) }
        let events = snapshots.flatMap(\.events)
        let report: [String: Any] = [
            "backend": session.isControlledTest ? "controlled_test_backend" : "native_EventKit",
            "permission": workspace.permission.rawValue,
            "native_read_completed": !session.isControlledTest && workspace.lastRefreshCompleted != nil,
            "source_count": snapshots.count,
            "calendar_count": snapshots.reduce(0) { $0 + $1.calendars.count },
            "occurrence_count": events.count,
            "recurring_count": events.filter(\.isRecurring).count,
            "all_day_count": events.filter { $0.span.isAllDay }.count,
            "read_only_count": events.filter { !$0.canEdit }.count,
            "remote_mutations_performed": false,
            "generated_at": Date().ISO8601Format()
        ]
        do {
            let data = try JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted, .sortedKeys])
            try FileManager.default.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
            try data.write(to: destination, options: .atomic)
            return true
        } catch { return false }
    }
}
#endif
