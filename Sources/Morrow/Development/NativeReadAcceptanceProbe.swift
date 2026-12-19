#if DEBUG
import Foundation
import MorrowCore

@MainActor
enum NativeReadAcceptanceProbe {
    static func run(session: ShellSession, to output: URL) async {
        let arguments = ProcessInfo.processInfo.arguments
        let retainedBefore = try? await session.local?.store?.googleDraft()
        var forcedRefresh: Bool?
        var refreshFailure: String?
        if arguments.contains("--google-force-refresh"), let providers = session.providers,
           let connection = providers.connections.first(where: { $0.isActive && $0.scopes.contains(GoogleScopes.ownedEvents) }) {
            do { forcedRefresh = try await providers.verifyNativeRefresh(connectionID: connection.id) }
            catch { forcedRefresh = false; refreshFailure = (error as? ProviderError ?? .invalidResponse).rawValue }
        }
        var reconciledEvent = false
        var stableEditIdentity = false
        var stableMeetLink = false
        let operations = (try? await session.local?.store?.googleOperations()) ?? []
        let creates = operations.filter { $0.kind == .event && $0.state == .succeeded && $0.draft?.title.hasPrefix("Morrow acceptance test") == true }
        let edits = operations.filter { $0.kind == .edit && $0.state == .succeeded && $0.draft?.title.hasPrefix("Morrow acceptance test") == true }
        if let edited = edits.first, let original = creates.first(where: { $0.eventID == edited.eventID && $0.connectionID == edited.connectionID }),
           let store = session.local?.store,
           let service = session.providers?.makeGoogleService(store: store, client: GoogleWorkspaceAPI()) {
            if let current = try? await service.reconcile(operationID: edited.id) {
                reconciledEvent = current.event?.summary == edited.draft?.title && current.state == .succeeded
                stableEditIdentity = original.eventID == current.eventID
                stableMeetLink = original.meetLink == current.meetLink && current.meetLink != nil
            }
        }
        let connections = session.providers?.connections.filter(\.isActive) ?? []
        let state = try? await session.local?.store?.state()
        let direct = state?.snapshots.filter { $0.sourceID.hasPrefix("google/") } ?? []
        var report: [String: Any] = [
            "probe": "phase06-native-read-restart",
            "checked_at": ISO8601DateFormatter().string(from: .now),
            "license_environment": "test_mode",
            "license_status": session.license?.snapshot.status.rawValue ?? "missing",
            "license_usable": session.license?.canUseApp == true,
            "license_fixture": session.license?.fixture == true || session.license?.unlockedFixture == true,
            "google_fixture": arguments.contains("--google-test-backend") || arguments.contains("--provider-test-backend"),
            "connected_accounts": connections.count,
            "ready_accounts": connections.filter { $0.health == .ready }.count,
            "read_permissions_present": !connections.isEmpty && connections.allSatisfy { GoogleScopes.permitsRead($0.scopes) },
            "meet_creation_granted": connections.contains { $0.scopes.contains(GoogleScopes.meetCreation) },
            "owned_events_granted": connections.contains { $0.scopes.contains(GoogleScopes.ownedEvents) },
            "provider_last_checked": connections.compactMap(\.lastChecked).map { ISO8601DateFormatter().string(from: $0) },
            "direct_calendar_snapshots": direct.count,
            "direct_last_success": direct.map { ISO8601DateFormatter().string(from: $0.lastSuccess) },
            "private_calendar_contents_recorded": false,
            "credential_values_recorded": false,
            "provider_mutations_performed": false
        ]
        report["real_standalone_meet_receipts"] = operations.filter { $0.kind == .meet && $0.state == .succeeded && $0.meetLink != nil }.count
        report["real_test_calendar_create_receipts"] = creates.count
        report["real_test_calendar_edit_receipts"] = edits.count
        report["test_invitation_request_accepted"] = creates.contains { $0.invitationRequestAccepted == true }
        report["test_event_reconciled_from_google"] = reconciledEvent
        report["test_edit_preserved_event_identity"] = stableEditIdentity
        report["test_edit_preserved_meet_link"] = stableMeetLink
        let testUIDs = Set(creates.compactMap { $0.event?.iCalUID })
        let invitedCopyAccounts = Set(direct.flatMap(\.events).filter { testUIDs.contains($0.externalUID ?? "") }.map { $0.identity.accountID })
        report["test_event_visible_in_account_count"] = invitedCopyAccounts.count
        report["email_delivery_verified"] = false
        let retainedAfter = try? await session.local?.store?.googleDraft()
        report["retained_draft_unchanged"] = session.local?.store != nil && retainedBefore == retainedAfter
        if let forcedRefresh { report["forced_real_google_refresh_passed"] = forcedRefresh }
        if let refreshFailure { report["refresh_failure"] = refreshFailure }
        if let data = try? JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted, .sortedKeys]) {
            try? data.write(to: output, options: .atomic)
        }
    }
}
#endif
