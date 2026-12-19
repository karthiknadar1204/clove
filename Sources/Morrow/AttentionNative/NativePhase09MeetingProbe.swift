#if DEBUG
import Foundation
import MorrowCore
import UserNotifications

@MainActor
enum NativePhase09MeetingProbe {
    static func run(session: ShellSession, to output: URL) async {
        var checks: [String: Bool] = [:]
        var counts: [String: Int] = [:]
        guard !session.isDevelopment, !session.isControlledTest,
              session.license?.canUseApp == true, session.license?.fixture == false, session.license?.unlockedFixture == false,
              let workspace = session.attention, workspace.notifications is NativeMeetingNotificationClient,
              let meetings = session.meetings, let local = session.local, let store = local.store,
              let providers = session.providers,
              let account = providers.connections.first(where: { connection in
                  connection.health == .ready && connection.scopes.contains(GoogleScopes.ownedEvents) && GoogleScopes.permitsRead(connection.scopes) &&
                  connection.calendars.contains { connection.selectedCalendarIDs.contains($0.id) && $0.accessRole == "owner" && $0.supportsMeet == true }
              }),
              let calendar = account.calendars.first(where: { account.selectedCalendarIDs.contains($0.id) && $0.accessRole == "owner" && $0.supportsMeet == true }),
              let service = providers.makeGoogleService(store: store, client: GoogleWorkspaceAPI()) else {
            checks["native_authorized_prerequisites"] = false; write(checks, counts: counts, to: output); return
        }
        checks["native_authorized_prerequisites"] = true
        let permission = await workspace.notifications.status()
        checks["existing_notification_permission"] = permission.canDeliver
        guard permission.canDeliver else { write(checks, counts: counts, to: output); return }
        let originalPreferences = workspace.preferences
        let originalFilter = workspace.acceptanceEventAliases
        let savedDelivery = workspace.notifications.onDelivered
        let marker = "Morrow Phase09 disposable meeting " + String(UUID().uuidString.prefix(8))
        var previousDraft: GoogleEventDraft?
        var previousDraftRead = false
        var createdID: String?
        var draft: GoogleEventDraft?
        var aliases = Set<String>()
        var notificationTokens = Set<String>()
        var deliveryCallbacks = 0
        let initialOpenCount = meetings.acceptedAutomaticOpenCount
        workspace.acceptanceEventAliases = []
        workspace.inputsChanged(); await workspace.waitForIdle()
        workspace.notifications.onDelivered = { token in
            if notificationTokens.contains(token) { deliveryCallbacks += 1 }
            savedDelivery?(token)
        }
        do {
            previousDraft = try await store.googleDraft(); previousDraftRead = true
            let start = Date(timeIntervalSince1970: Date().addingTimeInterval(35).timeIntervalSince1970.rounded(.down))
            let end = start.addingTimeInterval(300)
            let zone = calendar.timeZoneID ?? TimeZone.current.identifier
            let value = try GoogleEventDraft(connectionID: account.id, calendarID: calendar.id, title: marker, start: start, end: end,
                timeZoneID: zone, guests: [], invitationsConfirmed: false,
                scheduling: GoogleScheduleFields(span: .timed(start: start, end: end, timeZoneID: zone),
                    notes: "Disposable Phase09 notification and automatic-opening check. No guests.")).validated()
            draft = value
            var operation = try await service.saveScheduledEvent(draft: value)
            createdID = operation.eventID
            for _ in 0..<5 where operation.state != .succeeded || operation.meetLink == nil {
                try await Task.sleep(for: .seconds(1)); operation = try await service.reconcile(operationID: operation.id)
            }
            guard operation.state == .succeeded, let remote = operation.event, remote.meetLink != nil else { throw ProviderError.unknownOutcome }
            createdID = remote.id
            checks["actual_google_event_created_without_guests"] = (remote.attendees ?? []).isEmpty && value.guests.isEmpty
            checks["actual_google_meet_ready"] = remote.meetLink != nil
            try await freshRead(service: service, account: account, providers: providers, local: local)
            let sourceID = GoogleCalendarIdentity.sourceID(connectionID: account.id, calendarID: calendar.id)
            guard let canonical = local.readableState.visible.first(where: { event in
                event.records.contains { $0.identity.sourceID == sourceID && $0.identity.providerEventID == remote.id }
            }) else { throw ProviderError.notFound }
            aliases = AttentionEventMapping.aliases(canonical)
            let calendarKey = sourceID + ":" + calendar.id
            let mapped = AttentionEventMapping.events(local: local, providers: providers, now: .now, after: nil, reminderFor: workspace.reminder(for:))
                .first { !$0.aliases.isDisjoint(with: aliases) }
            checks["actual_cache_and_canonical_mapping"] = mapped != nil
            checks["actual_source_is_fresh_and_has_meet"] = mapped?.fresh == true && mapped?.meetURL != nil
            guard mapped?.fresh == true, mapped?.meetURL != nil, start > Date() else { throw ProviderError.stale }
            var temporary = AttentionPreferences()
            temporary.systemEnabled = true; temporary.leadMinutes = 0; temporary.autoOpenCalendars = [calendarKey]
            temporary.cancelCountdown = false
            workspace.acceptanceEventAliases = aliases; workspace.preferences = temporary
            await workspace.refreshStatus(); workspace.preferencesChanged(); await workspace.waitForIdle()
            checks["automation_scoped_to_disposable_occurrence"] = workspace.events.count == 1 && workspace.events.allSatisfy { !$0.aliases.isDisjoint(with: aliases) }
            guard let row = workspace.journal.record(aliases: aliases) else { throw ProviderError.storage }
            notificationTokens = Set(workspace.journal.notificationClaims.filter { $0.recordID == row.id }.map(\.id))
            counts["notification_claims_before_start"] = notificationTokens.count
            let pending = await UNUserNotificationCenter.current().pendingNotificationRequests()
            checks["actual_coordinator_notification_queued"] = notificationTokens.count == 1 && pending.contains {
                ($0.content.userInfo[NativeMeetingNotificationPayload.tokenKey] as? String).map(notificationTokens.contains) == true
            }
            let deadline = start.addingTimeInterval(25)
            var delivered = Set<String>()
            repeat {
                delivered = await workspace.notifications.deliveredTokens().intersection(notificationTokens)
                if meetings.acceptedAutomaticOpenCount > initialOpenCount && !delivered.isEmpty { break }
                try await Task.sleep(for: .milliseconds(250))
            } while Date() < deadline
            await workspace.waitForIdle()
            let openClaims = workspace.journal.autoOpenClaims.filter { $0.recordID == row.id && $0.state == .opened }
            checks["actual_native_notification_delivered"] = delivered.count == 1
            checks["actual_browser_launcher_completed_once"] = meetings.acceptedAutomaticOpenCount - initialOpenCount == 1
            checks["actual_coordinator_opened_journal"] = openClaims.count == 1
            for _ in 0..<2 {
                try await freshRead(service: service, account: account, providers: providers, local: local)
                workspace.inputsChanged(); await workspace.waitForIdle()
            }
            counts["actual_browser_open_completions"] = meetings.acceptedAutomaticOpenCount - initialOpenCount
            counts["actual_delivered_notification_tokens"] = delivered.count
            counts["foreground_delivery_callbacks"] = deliveryCallbacks
            counts["opened_claims_after_refresh"] = workspace.journal.autoOpenClaims.filter { $0.recordID == row.id && $0.state == .opened }.count
            checks["fresh_refresh_does_not_duplicate_open"] = meetings.acceptedAutomaticOpenCount - initialOpenCount == 1 && counts["opened_claims_after_refresh"] == 1
            checks["fresh_refresh_does_not_duplicate_notification"] = workspace.journal.notificationClaims.filter { $0.recordID == row.id }.count == 1 && deliveryCallbacks <= 1
            checks["pipeline_completed_without_error"] = true
        } catch { checks["pipeline_completed_without_error"] = false }

        workspace.acceptanceEventAliases = []
        if let row = workspace.journal.record(aliases: aliases) { workspace.journal.mute(recordID: row.id, now: .now) }
        workspace.preferences = originalPreferences; workspace.preferencesChanged(); await workspace.waitForIdle()
        checks["original_preferences_restored_in_memory"] = workspace.preferences == originalPreferences
        let saved = await workspace.flush()
        let persisted = try? await store.attentionState()
        checks["original_preferences_persisted"] = saved && persisted?.preferences == originalPreferences
        do {
            let operations = try await service.operations().filter { $0.kind == .event && $0.draft?.title == marker }
            for operation in operations {
                _ = try? await service.reconcile(operationID: operation.id)
                if createdID == nil { createdID = operation.eventID }
            }
            if let createdID, let draft {
                do {
                    let remote = try await service.loadEvent(connectionID: account.id, calendarID: calendar.id, eventID: createdID)
                    let deletion = try await service.deleteScheduledEvent(draft: draft, target: remote)
                    let reconciled = try await service.reconcile(operationID: deletion.id)
                    checks["disposable_google_event_deleted"] = reconciled.state == .succeeded
                } catch ProviderError.notFound { checks["disposable_google_event_deleted"] = true }
            } else { checks["disposable_google_event_deleted"] = operations.isEmpty }
            if previousDraftRead {
                if let current = try await store.googleDraft(), current.title == marker {
                    checks["original_google_draft_restored"] = try await store.replaceGoogleDraft(previousDraft, expected: current)
                } else { checks["original_google_draft_restored"] = try await store.googleDraft() == previousDraft }
            }
            try await freshRead(service: service, account: account, providers: providers, local: local)
            if let createdID {
                checks["deleted_event_removed_from_real_cache"] = !local.readableState.visible.contains { event in
                    event.records.contains { $0.identity.sourceID == GoogleCalendarIdentity.sourceID(connectionID: account.id, calendarID: calendar.id) && $0.identity.providerEventID == createdID }
                }
            }
            checks["cleanup_completed_without_error"] = true
        } catch { checks["cleanup_completed_without_error"] = false }
        let center = UNUserNotificationCenter.current()
        let deliveredIDs = await center.deliveredNotifications().filter {
            ($0.request.content.userInfo[NativeMeetingNotificationPayload.tokenKey] as? String).map(notificationTokens.contains) == true
        }.map(\.request.identifier)
        center.removeDeliveredNotifications(withIdentifiers: deliveredIDs)
        workspace.notifications.onDelivered = savedDelivery
        workspace.acceptanceEventAliases = originalFilter; workspace.inputsChanged(); await workspace.waitForIdle()
        checks["original_isolation_filter_restored"] = workspace.acceptanceEventAliases == originalFilter
        checks["only_redacted_booleans_and_counts_recorded"] = true
        write(checks, counts: counts, to: output)
    }

    private static func freshRead(service: GoogleWorkspaceService, account: ProviderConnection, providers: ProviderWorkspace, local: LocalWorkspace) async throws {
        try await service.sync(connectionID: account.id, windows: LoadedWindow.windows(now: .now, month: local.currentMonth))
        try await providers.reloadPresentation(); local.googleConnections = providers.connections; await local.reloadState()
    }

    private static func write(_ checks: [String: Bool], counts: [String: Int], to output: URL) {
        let report: [String: Any] = ["checks": checks, "counts": counts, "passed": !checks.isEmpty && checks.values.allSatisfy { $0 }]
        do {
            try FileManager.default.createDirectory(at: output.deletingLastPathComponent(), withIntermediateDirectories: true)
            try JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted, .sortedKeys]).write(to: output, options: .atomic)
        } catch { }
    }
}
#endif
