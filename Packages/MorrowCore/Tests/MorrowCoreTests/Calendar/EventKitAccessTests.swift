import EventKit
import Testing
@testable import MorrowCore

struct EventKitAccessTests {
    @Test func checkingStatusDoesNotPromptOrAssumeAccess() async throws {
        for type in [EKEntityType.event, .reminder] {
            let initial = EKEventStore.authorizationStatus(for: type)
            let start = ContinuousClock.now
            try await EventKitAccess.waitForAuthorization(of: type)
            let elapsed = start.duration(to: .now)
            #expect(EKEventStore.authorizationStatus(for: type) == initial)
            if initial == .notDetermined {
                #expect(elapsed >= .seconds(2))
            }
        }
    }

    @Test func cancellationStopsPermissionCheck() async {
        await #expect(throws: CancellationError.self) {
            try await Task {
                withUnsafeCurrentTask { $0?.cancel() }
                try await EventKitAccess.waitForAuthorization(of: .event)
            }.value
        }
    }
}
