import Foundation
import UserNotifications

@main
struct NativeAttentionCheck {
    @MainActor
    static func main() async throws {
        var checks = 0
        func check(_ value: Bool, _ message: String) {
            precondition(value, message); checks += 1
        }
        var now = Date(timeIntervalSince1970: 2_000_000_000)
        let notice = NativeMeetingNotice(identifier: "opaque-1", title: "Meeting starting soon", subtitle: "Google Meet",
                                         body: "Open Morrow to view this meeting.", fireDate: now.addingTimeInterval(120.25), sound: false, token: "token-1",
                                         showsJoinButton: true)
        let request = try NativeMeetingNotificationPayload.request(notice)
        check(request.identifier == "morrow.meeting.opaque-1", "Stable request identifier lost its namespace")
        check(request.content.userInfo.count == 1 && request.content.userInfo["morrow-token"] as? String == "token-1", "User info leaked meeting metadata")
        check(request.content.sound == nil, "Sound-disabled request contains sound")
        check(request.content.title == notice.title && request.content.body == notice.body, "Privacy-safe visible text changed")
        let trigger = request.trigger as! UNCalendarNotificationTrigger
        check(!trigger.repeats && trigger.dateComponents.timeZone?.secondsFromGMT() == 0, "Notification is recurring or uses a floating local time")
        let fire = trigger.dateComponents.date!
        check(fire >= notice.fireDate && fire.timeIntervalSince(notice.fireDate) < 1, "UTC trigger lost its intended instant")
        let same = try NativeMeetingNotificationPayload.request(notice)
        check(request.content.isEqual(same.content) && request.trigger!.isEqual(same.trigger), "Unchanged meeting produced a different native request")
        var loud = notice; loud.sound = true
        check(try NativeMeetingNotificationPayload.request(loud).content.sound != nil, "Opt-in sound was ignored")
        let category = NativeMeetingNotificationPayload.categoryDefinition()
        check(category.actions.count == 3 && category.options.contains(.customDismissAction), "Join/Snooze/Dismiss or native dismissal response is missing")
        check(category.actions[0].options.contains(.foreground) && !category.actions[1].options.contains(.foreground), "Snooze unexpectedly opens the app")
        var allDay = notice
        allDay.showsJoinButton = false
        let dayRequest = try NativeMeetingNotificationPayload.request(allDay)
        let dayCategory = NativeMeetingNotificationPayload.eventCategoryDefinition()
        check(dayRequest.identifier == request.identifier, "Changing to all day would duplicate the pending alert")
        check(dayRequest.content.categoryIdentifier == dayCategory.identifier && request.content.categoryIdentifier == category.identifier,
              "The notification category does not follow the event type")
        check(dayCategory.actions.map(\.identifier) == [NativeMeetingNotificationPayload.snoozeAction, NativeMeetingNotificationPayload.dismissAction],
              "All-day reminders must offer only Snooze and Dismiss")
        check(NativeMeetingNotificationPayload.token(dayRequest.content) == notice.token, "All-day responses lost their event token")
        for (identifier, action) in [(NativeMeetingNotificationPayload.joinAction, NativeMeetingResponse.Action.join),
                                     (NativeMeetingNotificationPayload.snoozeAction, .snooze),
                                     (NativeMeetingNotificationPayload.dismissAction, .dismiss),
                                     (UNNotificationDefaultActionIdentifier, .open), (UNNotificationDismissActionIdentifier, .dismiss)] {
            check(NativeMeetingNotificationPayload.response(actionIdentifier: identifier, token: "token-1")?.action == action, "Native response does not route to its user action")
        }
        check(NativeMeetingNotificationPayload.response(actionIdentifier: "foreign-action", token: "token-1") == nil, "Unrecognized action reached the app")
        let foreign = UNMutableNotificationContent(); foreign.categoryIdentifier = "another-feature"; foreign.userInfo = ["morrow-token": "token-1"]
        check(NativeMeetingNotificationPayload.token(foreign) == nil, "Another feature's notification token was accepted")
        var invalid = notice; invalid.token = "https://meet.google.com/private-code"
        do { _ = try NativeMeetingNotificationPayload.request(invalid); preconditionFailure("URL was accepted as an opaque token") }
        catch NativeNotificationFailure.invalidNotice { checks += 1 }
        check(!NativeNotificationStatus.notDetermined.canDeliver && !NativeNotificationStatus.denied.canDeliver, "Unapproved notifications are considered deliverable")
        check(!NativeNotificationStatus(authorization: .authorized).canDeliver, "Disabled alerts and Notification Center are considered deliverable")
        check(NativeNotificationStatus(authorization: .authorized, notificationCenterEnabled: true).canDeliver, "Notification Center-only delivery was rejected")

        let client = ControlledMeetingNotificationClient(now: { now })
        try await client.synchronize([notice])
        check(client.authorizationRequests == 0 && client.scheduled.isEmpty, "Scheduling asked for authorization or scheduled before permission")
        _ = try await client.requestAuthorization()
        try await client.synchronize([notice])
        check(client.authorizationRequests == 1 && client.scheduled.count == 1, "Explicit authorization did not enable scheduling")
        try await client.synchronize([notice])
        check(client.scheduled.count == 1, "An unchanged meeting duplicated its pending alert")
        var edited = notice; edited.title = "Updated title"
        try await client.synchronize([edited])
        check(client.scheduled[request.identifier]?.title == "Updated title", "Editing did not replace the pending request")
        now = now.addingTimeInterval(180)
        try await client.synchronize([], retaining: [request.identifier])
        check(client.scheduled.count == 1, "A retained past-fire pending request was removed prematurely")
        client.shouldPresent = { $0 == "token-1" }
        var delivered: [String] = []; client.onDelivered = { delivered.append($0) }
        client.deliver(token: "token-1")
        check(client.scheduled.isEmpty && delivered == ["token-1"], "Foreground delivery did not report its opaque token")
        try await client.synchronize([], retaining: [request.identifier])
        check(client.scheduled.isEmpty, "A retained ID recreated an already-delivered alert")
        check(await client.deliveredTokens() == ["token-1"], "Delivered-token recovery missed the alert")
        await client.removeDelivered()
        check(await client.deliveredTokens().isEmpty, "Privacy cleanup left delivered metadata")
        try await client.synchronize([notice])
        check(client.scheduled.isEmpty, "An expired notification was scheduled again")
        var future = notice; future.fireDate = now.addingTimeInterval(300)
        try await client.synchronize([future])
        await client.removeDelivered()
        check(client.scheduled.count == 1, "Removing delivered alerts also removed pending alerts")
        client.statusValue = .denied
        try await client.synchronize([], retaining: [request.identifier])
        check(client.scheduled.isEmpty, "Denied settings retained a pending request")
        client.respond(.join, token: "token-cold")
        client.respond(.join, token: "token-cold")
        var responses: [NativeMeetingResponse] = []; client.onResponse = { responses.append($0) }
        check(responses == [NativeMeetingResponse(action: .join, token: "token-cold")], "Cold-start response was lost or duplicated")
        client.onResponse = nil; client.onResponse = { responses.append($0) }
        check(responses.count == 1, "A delivered cold-start response was replayed")
        client.statusValue = .authorized
        try await client.synchronize([future])
        client.shouldPresent = { _ in false }; client.deliver(token: future.token)
        check(await client.deliveredTokens().isEmpty, "Foreground privacy veto allowed presentation")
        await client.removeAll()
        check(client.scheduled.isEmpty && client.delivered.isEmpty, "Disable did not remove this feature's alerts")

        let login = ControlledLoginItemClient(registrationResult: .requiresApproval)
        check(login.status() == .notRegistered && login.changes.isEmpty, "Startup automatically changed login registration")
        let pending = try await login.setEnabled(true)
        check(pending.needsApproval && !pending.isEnabled && login.settingsOpened, "Login approval requirement was mistaken for enabled")
        check(try await login.setEnabled(false) == .notRegistered, "Disabling did not unregister the login item")
        print("PASS \(checks) native notification payload, response, permission, reconciliation, privacy and login-policy checks; no OS authorization, notifications, or login registration")
    }
}
