#if DEBUG
import Foundation
import UserNotifications

@MainActor
enum NativeAttentionAcceptanceProbe {
    static func run(session: ShellSession, to output: URL) async {
        var report: [String: Any] = ["mode": "native", "permission_requested": false, "browser_opened": false,
                                   "synthetic_content_only": true, "login_item_modified": false]
        guard !session.isDevelopment, !session.isControlledTest, let workspace = session.attention,
              workspace.notifications is NativeMeetingNotificationClient else {
            report["native_client_available"] = false; write(report, to: output); return
        }
        report["native_client_available"] = true
        let status = await workspace.notifications.status()
        report["authorization"] = status.authorization.rawValue
        report["alerts_enabled"] = status.alertsEnabled
        report["notification_center_enabled"] = status.notificationCenterEnabled
        report["sounds_enabled"] = status.soundsEnabled
        report["login_status"] = workspace.login.status().rawValue
        guard status.canDeliver else {
            report["native_delivery_checked"] = false
            report["owner_notification_permission_needed"] = status.authorization == .notDetermined
            write(report, to: output); return
        }
        await workspace.stop()
        let client = workspace.notifications
        let savedPresentation = client.shouldPresent
        let savedDelivery = client.onDelivered
        let savedResponse = client.onResponse
        let center = UNUserNotificationCenter.current()
        let token = "acceptance-" + UUID().uuidString.lowercased()
        let canceledToken = token + "-cancel"
        let identifier = NativeMeetingNotificationPayload.prefix + token
        let canceledIdentifier = NativeMeetingNotificationPayload.prefix + canceledToken
        let tokens: Set<String> = [token, canceledToken]
        let identifiers = [identifier, canceledIdentifier]
        var foregroundDelivered = false
        client.shouldPresent = { tokens.contains($0) || savedPresentation?($0) == true }
        client.onDelivered = { value in
            if tokens.contains(value) { foregroundDelivered = true }
            else { savedDelivery?(value) }
        }
        client.onResponse = { value in if !tokens.contains(value.token) { savedResponse?(value) } }
        do {
            var categories = await center.notificationCategories()
            categories = categories.filter { $0.identifier != NativeMeetingNotificationPayload.category }
            categories.insert(NativeMeetingNotificationPayload.categoryDefinition())
            center.setNotificationCategories(categories)
            var notice = NativeMeetingNotice(identifier: identifier, title: "Morrow integration test", subtitle: "Generic test reminder",
                                            body: "Disposable test reminder. No calendar content is included.",
                                            fireDate: Date().addingTimeInterval(10), sound: false, token: token)
            try await center.add(NativeMeetingNotificationPayload.request(notice))
            let initial = await center.pendingNotificationRequests().filter { $0.identifier == identifier }
            report["initial_pending_found"] = initial.count == 1
            notice.body = "Generic privacy check. No meeting title or URL is included."
            notice.fireDate = Date().addingTimeInterval(3)
            try await center.add(NativeMeetingNotificationPayload.request(notice))
            let pending = await center.pendingNotificationRequests().filter { $0.identifier == identifier }
            report["stable_identifier_replaced_once"] = pending.count == 1
            report["replacement_is_generic"] = pending.first?.content.body == notice.body
            report["token_only_user_info"] = pending.first.map { $0.content.userInfo.count == 1 && $0.content.userInfo[NativeMeetingNotificationPayload.tokenKey] as? String == token } ?? false
            report["sound_disabled"] = pending.first?.content.sound == nil
            var canceled = notice
            canceled.identifier = canceledIdentifier; canceled.token = canceledToken; canceled.fireDate = Date().addingTimeInterval(30)
            try await center.add(NativeMeetingNotificationPayload.request(canceled))
            center.removePendingNotificationRequests(withIdentifiers: [canceledIdentifier])
            report["canceled_request_absent"] = !(await center.pendingNotificationRequests()).contains { $0.identifier == canceledIdentifier }
            let deadline = Date().addingTimeInterval(15)
            var delivered = false
            repeat {
                delivered = await center.deliveredNotifications().contains { $0.request.identifier == identifier }
                if delivered || Task.isCancelled { break }
                try await Task.sleep(for: .milliseconds(250))
            } while Date() < deadline
            report["native_delivery_checked"] = true
            report["actual_delivered_list_contains_test"] = delivered
            report["foreground_delivery_callback"] = foregroundDelivered
            report["focus_may_suppress_visible_banner"] = true
        } catch {
            report["native_operation_failed"] = true
        }
        center.removePendingNotificationRequests(withIdentifiers: identifiers)
        center.removeDeliveredNotifications(withIdentifiers: identifiers)
        report["cleanup_pending_empty"] = !(await center.pendingNotificationRequests()).contains { identifiers.contains($0.identifier) }
        report["cleanup_delivered_empty"] = !(await center.deliveredNotifications()).contains { identifiers.contains($0.request.identifier) }
        client.shouldPresent = savedPresentation; client.onDelivered = savedDelivery; client.onResponse = savedResponse
        await workspace.start(store: session.local?.store)
        report["workspace_restored"] = true
        write(report, to: output)
    }

    static func runLoginCycle(session: ShellSession, to output: URL) async {
        var report: [String: Any] = ["mode": "native_login_cycle", "browser_opened": false]
        guard !session.isDevelopment, !session.isControlledTest, let workspace = session.attention,
              workspace.login is NativeLoginItemClient else {
            report["native_client_available"] = false; write(report, to: output); return
        }
        let original = workspace.login.status()
        report["original_status"] = original.rawValue
        guard original == .notRegistered else {
            report["existing_registration_preserved"] = true
            report["cycle_skipped_for_existing_registration"] = true
            write(report, to: output); return
        }
        do {
            let registered = try await workspace.login.setEnabled(true)
            report["registration_status"] = registered.rawValue
            report["registered_or_owner_approval_required"] = registered == .enabled || registered == .requiresApproval
        } catch { report["registration_failed"] = true }
        do {
            let restored = try await workspace.login.setEnabled(false)
            report["restored_status"] = restored.rawValue
            report["original_registration_restored"] = restored == original
        } catch { report["restoration_failed"] = true; report["restored_status"] = workspace.login.status().rawValue }
        await workspace.refreshStatus()
        write(report, to: output)
    }

    private static func write(_ report: [String: Any], to output: URL) {
        guard let data = try? JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted, .sortedKeys]) else { return }
        try? FileManager.default.createDirectory(at: output.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: output, options: .atomic)
    }
}
#endif
