import Foundation
import Testing
@testable import MorrowCore

struct LicenseReleaseTests {
    private let verified = Date(timeIntervalSinceReferenceDate: 811_000_000)

    @Test(arguments: [LicenseSnapshot.Status.active, .offline])
    func accessRequiresACurrentThirtyDayWindow(_ status: LicenseSnapshot.Status) {
        let deadline = verified.addingTimeInterval(30 * 86_400)
        let snapshot = LicenseSnapshot(status: status, lastValidatedAt: verified, offlineUntil: deadline, hasActivation: true)
        #expect(snapshot.permitsUse(at: verified))
        #expect(snapshot.permitsUse(at: deadline.addingTimeInterval(-1)))
        #expect(snapshot.permitsUse(at: deadline) == false)
        #expect(snapshot.permitsUse(at: verified.addingTimeInterval(-60)) == false)
        #expect(LicenseSnapshot(status: status).permitsUse(at: verified) == false)
        let invalid = LicenseSnapshot(status: .invalid, lastValidatedAt: verified, offlineUntil: deadline, hasActivation: true)
        #expect(invalid.permitsUse(at: verified) == false)
    }

    @Test func validationScheduleIncludesTimeAsleep() {
        let attempt = LicenseClockSample(wall: verified, uptime: 300)
        let interval = LicenseConfiguration.validationInterval
        let awake = LicenseClockSample(wall: verified.addingTimeInterval(interval - 1), uptime: 300 + interval - 1)
        let slept = LicenseClockSample(wall: verified.addingTimeInterval(interval), uptime: 301)
        let rebooted = LicenseClockSample(wall: verified.addingTimeInterval(200), uptime: 10)
        let rollback = LicenseClockSample(wall: verified.addingTimeInterval(-60), uptime: 302)
        #expect(awake.canDeferValidation(since: attempt))
        #expect(slept.canDeferValidation(since: attempt) == false)
        #expect(rebooted.canDeferValidation(since: attempt) == false)
        #expect(rollback.canDeferValidation(since: attempt) == false)
    }

    @Test func storedLiveEnvironmentIsRejectedBeforeAnyNetworkCheck() throws {
        let meetpaw = try LicenseConfiguration.morrowSandbox()
        let data = try JSONEncoder().encode(meetpaw)
        let changed = String(decoding: data, as: UTF8.self).replacingOccurrences(of: "test_mode", with: "live_mode")
        #expect(throws: LicenseFailure.configuration) {
            try JSONDecoder().decode(LicenseConfiguration.self, from: Data(changed.utf8))
        }
    }
}
