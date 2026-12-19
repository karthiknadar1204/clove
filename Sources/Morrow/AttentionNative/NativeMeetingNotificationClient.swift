import AppKit
import Foundation
import UserNotifications

@MainActor
final class NativeMeetingNotificationClient: MeetingNotificationClient {
    var onResponse: ((NativeMeetingResponse) -> Void)? {
        didSet {
            guard let onResponse else { return }
            let responses = queuedResponses; queuedResponses = []
            for response in responses { onResponse(response) }
        }
    }
    var onDelivered: ((String) -> Void)?
    var shouldPresent: ((String) -> Bool)?
    private let center: UNUserNotificationCenter
    private var delegate: MeetingNotificationDelegate!
    private var queuedResponses: [NativeMeetingResponse] = []
    private var desired: [NativeMeetingNotice] = []
    private var retained: Set<String> = []
    private var revision: UInt64 = 0
    private var drainTask: Task<Void, Error>?
    private var categoriesInstalled = false

    init(center: UNUserNotificationCenter = .current()) {
        self.center = center
        delegate = MeetingNotificationDelegate(present: { [weak self] token, sound in
            guard let self, shouldPresent?(token) == true else { return [] }
            onDelivered?(token)
            return sound ? [.banner, .list, .sound] : [.banner, .list]
        }, respond: { [weak self] value in
            guard let self else { return }
            if let onResponse { onResponse(value) }
            else if !queuedResponses.contains(value) { queuedResponses.append(value) }
        })
        center.delegate = delegate
    }

    func status() async -> NativeNotificationStatus {
        let settings = await center.notificationSettings()
        let authorization: NativeNotificationStatus.Authorization
        switch settings.authorizationStatus {
        case .notDetermined: authorization = .notDetermined
        case .denied: authorization = .denied
        case .authorized: authorization = .authorized
        case .provisional: authorization = .provisional
        @unknown default: authorization = .unknown
        }
        let previews: NativeNotificationStatus.Previews
        switch settings.showPreviewsSetting {
        case .always: previews = .always
        case .whenAuthenticated: previews = .whenAuthenticated
        case .never: previews = .never
        @unknown default: previews = .unknown
        }
        return NativeNotificationStatus(authorization: authorization, alertsEnabled: settings.alertSetting == .enabled,
            soundsEnabled: settings.soundSetting == .enabled, notificationCenterEnabled: settings.notificationCenterSetting == .enabled,
            lockScreenEnabled: settings.lockScreenSetting == .enabled, previews: previews)
    }

    func requestAuthorization() async throws -> NativeNotificationStatus {
        try await installCategories()
        _ = try await center.requestAuthorization(options: [.alert, .sound])
        return await status()
    }

    func synchronize(_ notices: [NativeMeetingNotice], retaining identifiers: Set<String> = []) async throws {
        let normalized = try notices.map(NativeMeetingNotificationPayload.normalized)
        let retained = try Set(identifiers.map(NativeMeetingNotificationPayload.normalizedIdentifier))
        guard normalized.count <= NativeMeetingNotificationPayload.capacity,
              Set(normalized.map(\.identifier)).count == normalized.count else { throw NativeNotificationFailure.tooManyNotices }
        desired = normalized
        self.retained = retained
        revision &+= 1
        try await drain()
    }

    func deliveredTokens() async -> Set<String> {
        Set(await center.deliveredNotifications().compactMap {
            $0.request.identifier.hasPrefix(NativeMeetingNotificationPayload.prefix)
                ? NativeMeetingNotificationPayload.token($0.request.content) : nil
        })
    }

    func removeDelivered() async {
        let identifiers = await center.deliveredNotifications().map(\.request.identifier)
            .filter { $0.hasPrefix(NativeMeetingNotificationPayload.prefix) }
        center.removeDeliveredNotifications(withIdentifiers: identifiers)
    }

    func removeAll() async {
        desired = []; retained = []; revision &+= 1
        do { try await drain() } catch {
            let identifiers = await center.pendingNotificationRequests().map(\.identifier)
                .filter { $0.hasPrefix(NativeMeetingNotificationPayload.prefix) }
            center.removePendingNotificationRequests(withIdentifiers: identifiers)
        }
        await removeDelivered()
    }

    func openSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension") { NSWorkspace.shared.open(url) }
    }

    private func installCategories() async throws {
        guard !categoriesInstalled else { return }
        var categories = await center.notificationCategories()
        categories = categories.filter { $0.identifier != NativeMeetingNotificationPayload.category &&
                                         $0.identifier != NativeMeetingNotificationPayload.eventCategory }
        categories.insert(NativeMeetingNotificationPayload.categoryDefinition())
        categories.insert(NativeMeetingNotificationPayload.eventCategoryDefinition())
        center.setNotificationCategories(categories)
        categoriesInstalled = true
    }

    private func drain() async throws {
        if let drainTask { return try await drainTask.value }
        let task = Task { @MainActor [weak self] in
            guard let self else { return }
            defer { drainTask = nil }
            var handled: UInt64?
            while handled != revision {
                let current = revision
                try await reconcile(desired, retaining: retained, revision: current)
                handled = current
            }
        }
        drainTask = task
        try await task.value
    }

    private func reconcile(_ notices: [NativeMeetingNotice], retaining identifiers: Set<String>, revision expected: UInt64) async throws {
        try await installCategories()
        let authorization = await status()
        let eligible = authorization.canDeliver ? notices.filter { $0.fireDate > Date() } : []
        let pending = await center.pendingNotificationRequests().filter { $0.identifier.hasPrefix(NativeMeetingNotificationPayload.prefix) }
        guard revision == expected else { return }
        let requested = Dictionary(uniqueKeysWithValues: eligible.map { ($0.identifier, $0) })
        let retained = authorization.canDeliver ? identifiers : []
        let obsolete = pending.filter { requested[$0.identifier] == nil && !retained.contains($0.identifier) }.map(\.identifier)
        center.removePendingNotificationRequests(withIdentifiers: obsolete)
        let existing = Dictionary(uniqueKeysWithValues: pending.map { ($0.identifier, $0) })
        for notice in eligible {
            guard revision == expected else { return }
            guard notice.fireDate > Date() else { continue }
            let request = try NativeMeetingNotificationPayload.request(notice)
            guard let fireDate = (request.trigger as? UNCalendarNotificationTrigger)?.nextTriggerDate(), fireDate > Date() else { continue }
            if let old = existing[request.identifier], sameRequest(old, request) { continue }
            try await center.add(request)
        }
    }

    private func sameRequest(_ first: UNNotificationRequest, _ second: UNNotificationRequest) -> Bool {
        first.content.isEqual(second.content) && first.trigger?.isEqual(second.trigger) == true
    }
}

private final class MeetingNotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    let present: @MainActor @Sendable (String, Bool) -> UNNotificationPresentationOptions
    let respond: @MainActor @Sendable (NativeMeetingResponse) -> Void
    init(present: @escaping @MainActor @Sendable (String, Bool) -> UNNotificationPresentationOptions,
         respond: @escaping @MainActor @Sendable (NativeMeetingResponse) -> Void) {
        self.present = present; self.respond = respond
    }
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        guard notification.request.identifier.hasPrefix(NativeMeetingNotificationPayload.prefix),
              let token = NativeMeetingNotificationPayload.token(notification.request.content) else { return [] }
        let sound = notification.request.content.sound != nil
        return await present(token, sound)
    }
    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        guard response.notification.request.identifier.hasPrefix(NativeMeetingNotificationPayload.prefix),
              let token = NativeMeetingNotificationPayload.token(response.notification.request.content),
              let value = NativeMeetingNotificationPayload.response(actionIdentifier: response.actionIdentifier, token: token) else { return }
        await respond(value)
    }
}
