import Foundation

/// Google requests used by sync and durable operations. Mutations are explicit calls.
public protocol GoogleWorkspaceClient: Sendable {
    func changes(calendarID: String, cursor: String?, token: String) async throws -> GoogleChangeCursor
    func events(calendarID: String, windows: [LoadedWindow], timeZone: String, token: String) async throws -> [GoogleEventRecord]
    func createSpace(token: String) async throws -> GoogleMeetSpace
    func insert(_ operation: GoogleCreationOperation, token: String) async throws -> GoogleEventRecord
    func event(calendarID: String, eventID: String, token: String) async throws -> GoogleEventRecord
    func patch(_ operation: GoogleCreationOperation, token: String) async throws -> GoogleEventRecord
    func delete(_ operation: GoogleCreationOperation, token: String) async throws
}
public extension GoogleWorkspaceClient {
    func delete(_ operation: GoogleCreationOperation, token: String) async throws { throw ProviderError.unsupported }
}
