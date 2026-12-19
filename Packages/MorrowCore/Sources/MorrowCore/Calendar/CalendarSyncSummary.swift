import Foundation

public struct CalendarSyncSummary: Sendable {
    public struct Account: Identifiable, Sendable {
        public let id: String
        public let name: String
        public let calendarCount: Int
        public let oldestSuccess: Date
    }

    public let accounts: [Account]
    public let unavailableCount: Int
    public var isEmpty: Bool { accounts.isEmpty && unavailableCount == 0 }

    public init(visible state: LocalState, now: Date) {
        let failures = Set(state.failures.map(\.sourceID))
        unavailableCount = failures.subtracting(state.snapshots.map(\.sourceID)).count
        let stale = state.snapshots.filter { snapshot in
            snapshot.calendars.contains(where: \.isSelected) &&
                (snapshot.failureCategory != nil || failures.contains(snapshot.sourceID) || now.timeIntervalSince(snapshot.lastSuccess) > 3600)
        }
        let grouped = Dictionary(grouping: stale) { snapshot in
            if let id = GoogleCalendarIdentity.connectionID(sourceID: snapshot.sourceID) { return "google/" + id }
            return "apple/" + snapshot.sourceID
        }
        accounts = grouped.compactMap { key, snapshots in
            guard let oldest = snapshots.min(by: { $0.lastSuccess < $1.lastSuccess }) else { return nil }
            return Account(id: key, name: oldest.sourceName,
                           calendarCount: snapshots.reduce(0) { $0 + $1.calendars.filter(\.isSelected).count },
                           oldestSuccess: oldest.lastSuccess)
        }.sorted { ($0.name, $0.id) < ($1.name, $1.id) }
    }
}
