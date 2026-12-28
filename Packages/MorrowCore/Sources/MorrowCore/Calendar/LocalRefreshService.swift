import Foundation

public struct LocalRefreshService: Sendable {
    public let store: LocalStore
    public let source: any CalendarSource
    public init(store: LocalStore, source: any CalendarSource) { self.store = store; self.source = source }

    public func refresh(windows: [LoadedWindow], now: Date) async throws -> LocalState {
        let generation = await store.beginRefresh()
        let previous = try await LocalCalendarSelection(state: store.state())
        do {
            guard await source.authorization().canRead else { throw LocalDataError.calendarPermission }
            let results = try await source.fetch(windows: windows, selectedCalendars: previous.selectedKeys, now: now)
            try Task.checkCancellation()
            guard await source.authorization().canRead else { throw LocalDataError.calendarPermission }
            var returned = Set<String>()
            for result in results {
                switch result {
                case .success(let snapshot):
                    returned.insert(snapshot.sourceID)
                    try await store.apply(snapshot, generation: generation)
                case .failure(let sourceID, let category):
                    returned.insert(sourceID)
                    try await store.recordFailure(sourceID: sourceID, category: category, generation: generation, now: now)
                }
            }
            for id in previous.sourceIDs.subtracting(returned) {
                try await store.recordFailure(sourceID: id, category: .calendarReadFailed, generation: generation, now: now)
            }
        } catch is CancellationError { throw CancellationError() }
        catch {
            let denied = (error as? LocalDataError) == .calendarPermission
            for id in previous.sourceIDs {
                try await store.recordFailure(sourceID: id, category: denied ? .permissionDenied : .calendarReadFailed, generation: generation, now: now)
            }
            if denied { throw LocalDataError.calendarPermission }
            if previous.sourceIDs.isEmpty { throw LocalDataError.calendarReadFailed }
        }
        return try await store.state()
    }
}
