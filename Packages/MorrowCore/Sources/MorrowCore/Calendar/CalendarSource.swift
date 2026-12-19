import Foundation

public protocol CalendarSource: Sendable {
    func authorization() async -> CalendarPermission
    func requestAccess() async throws -> CalendarPermission
    func fetch(windows: [LoadedWindow], selectedCalendars: Set<String>?, now: Date) async throws -> [SourceFetchResult]
}
