#if DEBUG
import Foundation
import MorrowCore

@MainActor
enum AttentionCoordinatorProbe {
    static func run(session: ShellSession, to output: URL) async {
        guard ProcessInfo.processInfo.arguments.contains("--phase09-test-backend"), let workspace = session.attention,
              let client = workspace.notifications as? ControlledMeetingNotificationClient, let store = session.local?.store,
              var event = workspace.events.first else { return }
        var checks: [String: Bool] = [:]
        func settle() async { workspace.inputsChanged(); await workspace.waitForIdle() }
        checks["no_permission_request_at_start"] = client.authorizationRequests == 0
        checks["automatic_defaults_off"] = !workspace.systemEnabled && !workspace.fullScreen && workspace.preferences.autoOpenCalendars.isEmpty
        event.start = workspace.now.addingTimeInterval(600); event.end = event.start.addingTimeInterval(1800)
        workspace.controlledEventOverride = [event]
        await workspace.setSystemEnabled(true); await workspace.waitForIdle()
        checks["explicit_permission_once"] = client.authorizationRequests == 1
        checks["one_native_request"] = client.scheduled.count == 1
        session.privateTitles = true; await workspace.waitForIdle()
        checks["private_payload"] = client.scheduled.count == 1 && client.scheduled.values.allSatisfy { !$0.title.contains(event.title) && !$0.subtitle.contains(event.calendarLabel) && !$0.body.contains(event.title) }
        session.privateTitles = false; await workspace.waitForIdle()
        workspace.showCurrent(eventID: event.id); workspace.snooze(); await workspace.waitForIdle()
        checks["snooze_persisted"] = workspace.journal.records.filter { $0.snoozedUntil != nil }.count == 1 && client.scheduled.count == 1
        event.start = workspace.now.addingTimeInterval(900); event.end = event.start.addingTimeInterval(1800)
        workspace.controlledEventOverride = [event]; await settle()
        checks["edit_replaces_snooze"] = workspace.journal.records.allSatisfy { $0.snoozedUntil == nil } && client.scheduled.count == 1
        var merged = event; merged.id = "merged-test"; merged.aliases.insert("second-trusted-source")
        workspace.controlledEventOverride = [merged]; await settle()
        checks["merge_one_record_one_request"] = workspace.journal.records.count == 1 && client.scheduled.count == 1
        workspace.controlledEventOverride = []; await settle()
        checks["cancel_removes_pending"] = client.scheduled.isEmpty
        workspace.controlledEventOverride = [merged]; merged.fresh = false; workspace.controlledEventOverride = [merged]; await settle()
        checks["stale_source_blocks_effects"] = client.scheduled.isEmpty
        merged.fresh = true; workspace.controlledEventOverride = [merged]
        client.statusValue = .denied; await workspace.refreshStatus(); await workspace.waitForIdle()
        checks["later_disabled_cleans_queue"] = client.scheduled.isEmpty
        checks["denial_keeps_join"] = workspace.current?.meetURL != nil || workspace.next?.meetURL != nil
        client.statusValue = .authorized; await workspace.refreshStatus(); await workspace.waitForIdle()
        checks["restored_permission_reschedules"] = client.scheduled.count == 1
        workspace.showCurrent(eventID: merged.id); workspace.mute(); await workspace.waitForIdle()
        checks["mute_only_occurrence"] = workspace.journal.records.filter(\.muted).count == 1 && client.scheduled.isEmpty
        var auto = merged; auto.id = "automatic-test"; auto.aliases = ["automatic-test"]; auto.start = workspace.now.addingTimeInterval(10); auto.end = auto.start.addingTimeInterval(1800)
        workspace.controlledEventOverride = [auto]; workspace.preferences.autoOpenCalendars = ["test-work"]; await settle()
        checks["opted_countdown"] = workspace.autoOpenDeadline == auto.start
        workspace.cancelAutomaticOpen(); await workspace.waitForIdle()
        workspace.controlledNow = auto.start; await settle()
        checks["cancel_blocks_open"] = workspace.journal.autoOpenClaims.filter { $0.state == .opened }.isEmpty
        auto.id = "automatic-next"; auto.aliases = ["automatic-next"]; auto.start = workspace.now.addingTimeInterval(10); auto.end = auto.start.addingTimeInterval(1800)
        workspace.controlledEventOverride = [auto]; await settle(); workspace.controlledNow = auto.start; await settle()
        checks["automatic_open_once"] = workspace.journal.autoOpenClaims.filter { $0.state == .opened }.count == 1
        workspace.suspend(); await workspace.waitForIdle(); workspace.wake(); await workspace.waitForIdle()
        await settle()
        checks["wake_no_duplicate_open"] = workspace.journal.autoOpenClaims.filter { $0.state == .opened }.count == 1
        auto.id = "late-test"; auto.aliases = ["late-test"]; auto.start = workspace.now.addingTimeInterval(-5); auto.end = auto.start.addingTimeInterval(1800)
        workspace.controlledEventOverride = [auto]; await settle()
        checks["late_start_keeps_cancel_window"] = workspace.autoOpenDeadline == workspace.now.addingTimeInterval(10) && workspace.journal.autoOpenClaims.filter { $0.state == .opened }.count == 1
        workspace.cancelAutomaticOpen(); await workspace.waitForIdle()
        auto.id = "manual-next"; auto.aliases = ["manual-next"]; auto.start = workspace.now.addingTimeInterval(10); auto.end = auto.start.addingTimeInterval(1800)
        workspace.controlledEventOverride = [auto]; await settle()
        let manualAllowed = await workspace.prepareManualOpen(occurrenceID: auto.id)
        workspace.controlledNow = auto.start; await settle()
        checks["manual_preclaim_blocks_auto"] = manualAllowed && workspace.journal.autoOpenClaims.filter { $0.state == .opened }.count == 1
        do {
            let persisted = try await store.attentionState()
            checks["durable_separate_journals"] = persisted.journal.autoOpenClaims.contains { $0.state == .opened } && !persisted.journal.manualOpenClaims.isEmpty && !persisted.journal.notificationClaims.isEmpty
        } catch { checks["durable_separate_journals"] = false }
        var custom = event
        custom.id = "custom"; custom.aliases = [custom.id]
        custom.start = workspace.now.addingTimeInterval(3600); custom.end = custom.start.addingTimeInterval(1800)
        custom.reminder = .minutesBefore(15)
        workspace.controlledEventOverride = [custom]; await settle()
        let notice = client.scheduled.values.first
        checks["custom_timed_lead"] = client.scheduled.count == 1 && notice?.fireDate == custom.start.addingTimeInterval(-900) && notice?.showsJoinButton == true
        custom.reminder = .off
        workspace.controlledEventOverride = [custom]; await settle()
        checks["disable_cancels_timed_alert"] = client.scheduled.isEmpty && notice.map { client.shouldPresent?($0.token) == false } == true
        let tomorrow = LocalDay(containing: workspace.now, in: .gmt).adding(days: 1)
        if let start = tomorrow?.date(in: .gmt), let end = tomorrow?.adding(days: 2)?.date(in: .gmt) {
            var day = event
            day.id = "all-day"; day.aliases = [day.id]; day.start = start; day.end = end
            day.allDayTimeZone = .gmt; day.reminder = .day(daysBefore: 0, hour: 9, minute: 15)
            workspace.controlledEventOverride = [day]; session.privateTitles = true; await settle()
            let dayNotice = client.scheduled.values.first
            checks["explicit_day_time"] = client.scheduled.count == 1 && dayNotice?.fireDate == start.addingTimeInterval(9 * 3600 + 900)
            checks["private_day_text"] = dayNotice?.title == "All-day event" && dayNotice?.body == AttentionText.interval(day) && dayNotice?.showsJoinButton == false
            checks["day_excluded_from_next"] = workspace.next == nil && workspace.autoOpenDeadline == nil
            workspace.controlledNow = start; await settle()
            checks["day_excluded_from_ongoing_and_open"] = workspace.ongoing == nil && workspace.autoOpenDeadline == nil && workspace.journal.autoOpenClaims.filter { $0.state == .opened }.count == 1
            if let dayNotice {
                workspace.controlledNow = dayNotice.fireDate
                client.deliver(token: dayNotice.token); await settle()
                checks["day_delivers_once"] = client.delivered.contains(dayNotice.token) && client.scheduled.isEmpty
                client.respond(.snooze, token: dayNotice.token); await settle()
                checks["day_snoozes"] = client.scheduled.values.first?.fireDate == dayNotice.fireDate.addingTimeInterval(Double(workspace.snoozeMinutes * 60))
            } else { checks["day_delivery"] = false }
            session.privateTitles = false
        } else { checks["day_range"] = false }
        workspace.preferences = AttentionPreferences(); workspace.controlledEventOverride = []; await settle()
        let report: [String: Any] = ["kind": "controlled-app-coordinator", "checks": checks, "passed": checks.values.allSatisfy { $0 }, "count": checks.count]
        do { try FileManager.default.createDirectory(at: output.deletingLastPathComponent(), withIntermediateDirectories: true)
            try JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted, .sortedKeys]).write(to: output, options: .atomic)
        } catch { }
    }
}
#endif
