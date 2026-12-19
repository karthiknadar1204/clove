import Foundation
import Testing
@testable import MorrowCore

/// Explicit operator-run acceptance check. Normal unit tests never call Dodo.
struct DodoSandboxAcceptanceTests {
    @Test(.enabled(if: ProcessInfo.processInfo.environment["MORROW_SANDBOX_LICENSE"] != nil))
    func realSandboxActivationLimitValidationAndSlotRelease() async throws {
        guard let input = ProcessInfo.processInfo.environment["MORROW_SANDBOX_LICENSE"] else { return }
        let key = try LicenseKey(input)
        let client = DodoLicenseClient()
        if ProcessInfo.processInfo.environment["MORROW_SANDBOX_EXPECT_REVOKED"] == "1" {
            let probe = try #require(ProcessInfo.processInfo.environment["MORROW_SANDBOX_INSTANCE_ID"])
            try #require(!probe.isEmpty)
            #expect(try await !client.validate(key, instanceID: probe))
            let unexpected: LicenseActivation
            do {
                unexpected = try await client.activate(key, name: "Morrow revoked check")
            } catch LicenseFailure.invalidKey { return }
            Issue.record("Dodo accepted an activation for a disabled license")
            try await client.deactivate(key, instanceID: unexpected.instanceID)
            return
        }
        let configuration: LicenseConfiguration
        switch ProcessInfo.processInfo.environment["MORROW_SANDBOX_TARGET"] {
        case "meetpaw": configuration = try .legacyMeetpawSandbox()
        case "ridge", nil: configuration = try .morrowSandbox()
        default: throw LicenseFailure.configuration
        }
        let occupied = try #require(Int(ProcessInfo.processInfo.environment["MORROW_SANDBOX_OCCUPIED_SLOTS"] ?? "0"))
        try #require((0..<LicenseConfiguration.activationLimit).contains(occupied))
        var instances: [String] = []
        do {
            for slot in occupied..<LicenseConfiguration.activationLimit {
                let activation = try await client.activate(key, name: "Morrow sandbox \(slot + 1)")
                instances.append(activation.instanceID)
                try #require(activation.belongs(to: configuration))
                for _ in 0..<3 { #expect(try await client.validate(key, instanceID: activation.instanceID)) }
            }
            let rejectedAtLimit: Bool
            do {
                let unexpected = try await client.activate(key, name: "Morrow sandbox C blocked")
                instances.append(unexpected.instanceID)
                rejectedAtLimit = false
            } catch LicenseFailure.deviceLimit { rejectedAtLimit = true }
            try #require(rejectedAtLimit, "Dodo accepted a third activation despite the configured two-Mac limit")

            let released = try #require(instances.last)
            try await client.deactivate(key, instanceID: released)
            instances.removeLast()
            #expect(try await !client.validate(key, instanceID: released))
            let replacement = try await client.activate(key, name: "Morrow sandbox C freed slot")
            instances.append(replacement.instanceID)
            #expect(replacement.belongs(to: configuration))
            #expect(try await client.validate(key, instanceID: replacement.instanceID))
        } catch { Issue.record(error) }
        for instance in instances {
            do {
                try await client.deactivate(key, instanceID: instance)
                #expect(try await !client.validate(key, instanceID: instance))
            } catch { Issue.record(error) }
        }
    }
}
