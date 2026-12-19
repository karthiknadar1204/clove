#if DEBUG
import Foundation

@MainActor
final class ControlledMeetingNotificationClient: MeetingNotificationClient {
    var onResponse: ((NativeMeetingResponse) -> Void)? {
        didSet {
            guard let onResponse else { return }
            let values = queuedResponses; queuedResponses = []
            for response in values { onResponse(response) }
        }
    }
    var onDelivered: ((String) -> Void)?
    var shouldPresent: ((String) -> Bool)?
    var statusValue: NativeNotificationStatus
    var requestResult: NativeNotificationStatus
    private(set) var authorizationRequests = 0
    private(set) var scheduled: [String: NativeMeetingNotice] = [:]
    private(set) var delivered: Set<String> = []
    private(set) var settingsOpened = false
    private var queuedResponses: [NativeMeetingResponse] = []
    private let now: () -> Date

    init(status: NativeNotificationStatus = .notDetermined, requestResult: NativeNotificationStatus = .authorized,
         now: @escaping () -> Date = { Date() }) {
        statusValue = status; self.requestResult = requestResult; self.now = now
    }
    func status() async -> NativeNotificationStatus { statusValue }
    func requestAuthorization() async throws -> NativeNotificationStatus {
        authorizationRequests += 1; statusValue = requestResult; return statusValue
    }
    func synchronize(_ notices: [NativeMeetingNotice], retaining identifiers: Set<String> = []) async throws {
        let values = try notices.map(NativeMeetingNotificationPayload.normalized)
        guard values.count <= NativeMeetingNotificationPayload.capacity,
              Set(values.map(\.identifier)).count == values.count else { throw NativeNotificationFailure.tooManyNotices }
        let retained = try Set(identifiers.map(NativeMeetingNotificationPayload.normalizedIdentifier))
        guard statusValue.canDeliver else { scheduled = [:]; return }
        scheduled = scheduled.filter { retained.contains($0.key) }
        for notice in values where notice.fireDate > now() { scheduled[notice.identifier] = notice }
    }
    func deliveredTokens() async -> Set<String> { delivered }
    func removeDelivered() async { delivered = [] }
    func removeAll() async { scheduled = [:]; delivered = [] }
    func openSettings() { settingsOpened = true }
    func deliver(token: String) {
        scheduled = scheduled.filter { $0.value.token != token }
        guard shouldPresent?(token) == true else { return }
        delivered.insert(token); onDelivered?(token)
    }
    func respond(_ action: NativeMeetingResponse.Action, token: String) {
        let value = NativeMeetingResponse(action: action, token: token)
        if let onResponse { onResponse(value) }
        else if !queuedResponses.contains(value) { queuedResponses.append(value) }
    }
}
#endif
