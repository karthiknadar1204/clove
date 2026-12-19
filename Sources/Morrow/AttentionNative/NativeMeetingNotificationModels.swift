import Foundation

struct NativeMeetingNotice: Equatable, Sendable {
    var identifier: String
    var title: String
    var subtitle: String
    var body: String
    var fireDate: Date
    var sound: Bool
    var token: String
    var showsJoinButton = false
}

struct NativeMeetingResponse: Equatable, Sendable {
    enum Action: String, Sendable { case join, snooze, dismiss, open }
    var action: Action
    var token: String
}

struct NativeNotificationStatus: Equatable, Sendable {
    enum Authorization: String, Sendable { case notDetermined, denied, authorized, provisional, ephemeral, unknown }
    enum Previews: String, Sendable { case always, whenAuthenticated, never, unknown }
    var authorization: Authorization
    var alertsEnabled: Bool
    var soundsEnabled: Bool
    var notificationCenterEnabled: Bool
    var lockScreenEnabled: Bool
    var previews: Previews

    init(authorization: Authorization, alertsEnabled: Bool = false, soundsEnabled: Bool = false,
         notificationCenterEnabled: Bool = false, lockScreenEnabled: Bool = false, previews: Previews = .unknown) {
        self.authorization = authorization; self.alertsEnabled = alertsEnabled; self.soundsEnabled = soundsEnabled
        self.notificationCenterEnabled = notificationCenterEnabled; self.lockScreenEnabled = lockScreenEnabled; self.previews = previews
    }

    var canDeliver: Bool {
        [.authorized, .provisional, .ephemeral].contains(authorization) && (alertsEnabled || notificationCenterEnabled)
    }

    static let notDetermined = Self(authorization: .notDetermined)
    static let denied = Self(authorization: .denied)
    static let authorized = Self(authorization: .authorized, alertsEnabled: true, soundsEnabled: true,
                                  notificationCenterEnabled: true, lockScreenEnabled: true, previews: .whenAuthenticated)
}

enum NativeNotificationFailure: Error {
    case invalidNotice, tooManyNotices
}

@MainActor
protocol MeetingNotificationClient: AnyObject {
    var onResponse: ((NativeMeetingResponse) -> Void)? { get set }
    var onDelivered: ((String) -> Void)? { get set }
    var shouldPresent: ((String) -> Bool)? { get set }
    func status() async -> NativeNotificationStatus
    func requestAuthorization() async throws -> NativeNotificationStatus
    func synchronize(_ notices: [NativeMeetingNotice], retaining identifiers: Set<String>) async throws
    func deliveredTokens() async -> Set<String>
    func removeDelivered() async
    func removeAll() async
    func openSettings()
}

extension MeetingNotificationClient {
    func synchronize(_ notices: [NativeMeetingNotice]) async throws {
        try await synchronize(notices, retaining: [])
    }
}
