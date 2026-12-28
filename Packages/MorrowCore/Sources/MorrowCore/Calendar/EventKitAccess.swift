import EventKit

public enum EventKitAccess {
    public static func waitForAuthorization(of type: EKEntityType) async throws {
        try Task.checkCancellation()
        let deadline = ContinuousClock.now + .seconds(2)
        while EKEventStore.authorizationStatus(for: type) == .notDetermined && ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(100))
        }
    }
}
