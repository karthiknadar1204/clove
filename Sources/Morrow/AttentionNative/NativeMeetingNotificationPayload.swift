import Foundation
import UserNotifications

enum NativeMeetingNotificationPayload {
    static let prefix = "morrow.meeting."
    static let category = "MORROW_MEETING"
    static let eventCategory = "MORROW_EVENT"
    static let tokenKey = "morrow-token"
    static let joinAction = "MORROW_MEETING_JOIN"
    static let snoozeAction = "MORROW_MEETING_SNOOZE"
    static let dismissAction = "MORROW_MEETING_DISMISS"
    static let capacity = 64

    static func normalizedIdentifier(_ value: String) throws -> String {
        guard isOpaque(value) else { throw NativeNotificationFailure.invalidNotice }
        return value.hasPrefix(prefix) ? value : prefix + value
    }

    static func normalized(_ notice: NativeMeetingNotice) throws -> NativeMeetingNotice {
        guard isOpaque(notice.identifier), isOpaque(notice.token), notice.fireDate.timeIntervalSince1970.isFinite,
              !notice.title.isEmpty, notice.title.count <= 512, notice.subtitle.count <= 1024, notice.body.count <= 2048 else {
            throw NativeNotificationFailure.invalidNotice
        }
        var value = notice
        value.identifier = try normalizedIdentifier(value.identifier)
        return value
    }

    static func request(_ notice: NativeMeetingNotice) throws -> UNNotificationRequest {
        let value = try normalized(notice)
        let content = UNMutableNotificationContent()
        content.title = value.title; content.subtitle = value.subtitle; content.body = value.body
        content.categoryIdentifier = value.showsJoinButton ? category : eventCategory
        content.userInfo = [tokenKey: value.token]
        content.sound = value.sound ? .default : nil
        var calendar = Calendar(identifier: .gregorian); calendar.timeZone = .gmt
        let rounded = Date(timeIntervalSince1970: value.fireDate.timeIntervalSince1970.rounded(.up))
        var date = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: rounded)
        date.timeZone = .gmt; date.calendar = calendar
        return UNNotificationRequest(identifier: value.identifier, content: content,
                                     trigger: UNCalendarNotificationTrigger(dateMatching: date, repeats: false))
    }

    static func categoryDefinition() -> UNNotificationCategory {
        let join = UNNotificationAction(identifier: joinAction, title: "Join meeting", options: [.foreground])
        return UNNotificationCategory(identifier: category, actions: [join] + reminderActions, intentIdentifiers: [], options: [.customDismissAction])
    }

    static func eventCategoryDefinition() -> UNNotificationCategory {
        UNNotificationCategory(identifier: eventCategory, actions: reminderActions, intentIdentifiers: [], options: [.customDismissAction])
    }

    private static var reminderActions: [UNNotificationAction] {
        [
            UNNotificationAction(identifier: snoozeAction, title: "Snooze", options: []),
            UNNotificationAction(identifier: dismissAction, title: "Dismiss", options: [])
        ]
    }

    static func token(_ content: UNNotificationContent) -> String? {
        guard content.categoryIdentifier == category || content.categoryIdentifier == eventCategory,
              let value = content.userInfo[tokenKey] as? String, isOpaque(value) else { return nil }
        return value
    }

    static func response(actionIdentifier: String, token: String) -> NativeMeetingResponse? {
        guard isOpaque(token) else { return nil }
        let action: NativeMeetingResponse.Action
        switch actionIdentifier {
        case joinAction: action = .join
        case snoozeAction: action = .snooze
        case dismissAction, UNNotificationDismissActionIdentifier: action = .dismiss
        case UNNotificationDefaultActionIdentifier: action = .open
        default: return nil
        }
        return NativeMeetingResponse(action: action, token: token)
    }

    private static func isOpaque(_ value: String) -> Bool {
        !value.isEmpty && value.count <= 256 && value.utf8.allSatisfy {
            (48...57).contains($0) || (65...90).contains($0) || (97...122).contains($0) || [45, 46, 58, 95].contains($0)
        }
    }
}
