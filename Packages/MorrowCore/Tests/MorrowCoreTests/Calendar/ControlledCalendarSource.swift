import Foundation
@testable import MorrowCore

actor ControlledCalendarSource: CalendarSource {
    var permission: CalendarPermission = .fullAccess
    var results: [SourceFetchResult] = []
    var suspended = false
    private var readCount = 0
    private var waitingForStart: CheckedContinuation<Void, Never>?
    private var firstRead: CheckedContinuation<[SourceFetchResult], any Error>?
    func authorization() -> CalendarPermission { permission }
    func requestAccess() -> CalendarPermission { permission }
    func setResults(_ values: [SourceFetchResult]) { results = values }
    func setPermission(_ value: CalendarPermission) { permission = value }
    func suspendFirstRead() { suspended = true }
    func count() -> Int { readCount }
    func fetch(windows: [LoadedWindow], selectedCalendars: Set<String>?, now: Date) async throws -> [SourceFetchResult] {
        readCount += 1
        if suspended && readCount == 1 {
            return try await withCheckedThrowingContinuation { continuation in
                firstRead = continuation; waitingForStart?.resume(); waitingForStart = nil
            }
        }
        return results
    }
    func waitForFirstRead() async {
        if firstRead != nil { return }
        await withCheckedContinuation { waitingForStart = $0 }
    }
    func releaseFirst(with results: [SourceFetchResult]) { firstRead?.resume(returning: results); firstRead = nil }
}
