#if DEBUG
import Foundation
import MorrowCore

/// An explicit live acceptance check. It creates one labelled event without guests.
@MainActor
enum NativeGoogleTimeoutProbe {
    static func run(session: ShellSession, to output: URL) async {
        let arguments = ProcessInfo.processInfo.arguments
        let fixture = arguments.contains("--google-test-backend") || arguments.contains("--provider-test-backend")
            || session.license?.fixture == true || session.license?.unlockedFixture == true
        var previousDraft: GoogleEventDraft?
        var writtenDraft: GoogleEventDraft?
        var probeOperationID: String?
        var report: [String: Any] = [
            "probe": "phase06-live-insert-response-loss",
            "checked_at": ISO8601DateFormatter().string(from: .now),
            "fixture": fixture,
            "invitations_requested": false,
            "credential_values_recorded": false,
            "passed": false
        ]
        do {
            guard !fixture, session.license?.canUseApp == true,
                  let store = session.local?.store, let providers = session.providers,
                  let account = providers.connections.first(where: { $0.isActive && $0.scopes.contains(GoogleScopes.ownedEvents) }),
                  let calendar = account.calendars.first(where: { $0.accessRole == "owner" && $0.supportsMeet == true }) else { throw ProviderError.missingPermission }
            // Run only after the explicit UI acceptance event. Never replace unfinished user work.
            guard let retained = try await store.googleDraft(),
                  let receipt = try await store.googleOperations().first(where: { $0.id == retained.editingOperationID && $0.state == .succeeded }),
                  var completed = receipt.draft,
                  completed.title.hasPrefix("Morrow acceptance test") || completed.title.hasPrefix("Morrow response-loss acceptance") else { throw ProviderError.stale }
            completed.editingOperationID = receipt.id
            guard retained == completed else { throw ProviderError.stale }
            previousDraft = retained
            let transport = LostInsertResponseClient()
            guard let service = providers.makeGoogleService(store: store, client: transport) else { throw ProviderError.configuration }
            let start = Date().addingTimeInterval(7200)
            let draft = try GoogleEventDraft(connectionID: account.id, calendarID: calendar.id,
                                        title: "Morrow response-loss acceptance — disposable " + String(UUID().uuidString.prefix(6)), start: start,
                                        end: start.addingTimeInterval(600), timeZoneID: calendar.timeZoneID ?? TimeZone.current.identifier).validated()
            writtenDraft = draft
            let unknown = try await service.createEvent(draft: draft)
            probeOperationID = unknown.id
            report["provider_mutations_performed"] = true
            report["unknown_outcome_saved"] = unknown.state == .unknown
            var retryRefused = false
            do { _ = try await service.retryEvent(operationID: unknown.id) }
            catch ProviderError.conflict { retryRefused = true }
            let recovered = try await service.reconcile(operationID: unknown.id)
            let count = await transport.insertCount
            let sameEvent = recovered.eventID == unknown.eventID && recovered.event?.id == unknown.eventID
            report["transport_failure_injected_after_real_insert"] = true
            report["insert_call_count"] = count
            report["retry_refused_existing_event"] = retryRefused
            report["reconciled_by_google_get"] = recovered.state == .succeeded
            report["same_event_identity"] = sameEvent
            report["conference_status"] = recovered.event?.conferenceState ?? "unknown"
            report["passed"] = unknown.state == .unknown && retryRefused && recovered.state == .succeeded && sameEvent && count == 1
        } catch {
            report["error"] = (error as? ProviderError ?? .invalidResponse).rawValue
        }
        if let previousDraft, let store = session.local?.store {
            do {
                let current = try await store.googleDraft()
                if let writtenDraft {
                    var completed = writtenDraft
                    completed.editingOperationID = probeOperationID
                    if current == writtenDraft || current == completed { try await store.saveGoogleDraft(previousDraft) }
                }
                let restored = try await store.googleDraft() == previousDraft
                report["previous_test_draft_restored"] = restored
                if !restored { report["passed"] = false }
            } catch { report["previous_test_draft_restored"] = false; report["passed"] = false }
        }
        if let data = try? JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted, .sortedKeys]) {
            try? data.write(to: output, options: .atomic)
        }
    }
}

/// Sends the real request once, then discards its successful response at the app boundary.
/// All subsequent reads use Google; no server response or success is fabricated.
private actor LostInsertResponseClient: GoogleWorkspaceClient {
    private let base = GoogleWorkspaceAPI()
    private(set) var insertCount = 0
    func changes(calendarID: String, cursor: String?, token: String) async throws -> GoogleChangeCursor {
        try await base.changes(calendarID: calendarID, cursor: cursor, token: token)
    }
    func events(calendarID: String, windows: [LoadedWindow], timeZone: String, token: String) async throws -> [GoogleEventRecord] {
        try await base.events(calendarID: calendarID, windows: windows, timeZone: timeZone, token: token)
    }
    func createSpace(token: String) async throws -> GoogleMeetSpace { throw ProviderError.unsupported }
    func insert(_ operation: GoogleCreationOperation, token: String) async throws -> GoogleEventRecord {
        guard insertCount == 0 else { throw ProviderError.unsupported }
        insertCount += 1
        _ = try await base.insert(operation, token: token)
        throw ProviderError.timedOut
    }
    func event(calendarID: String, eventID: String, token: String) async throws -> GoogleEventRecord {
        try await base.event(calendarID: calendarID, eventID: eventID, token: token)
    }
    func patch(_ operation: GoogleCreationOperation, token: String) async throws -> GoogleEventRecord { throw ProviderError.unsupported }
}
#endif
