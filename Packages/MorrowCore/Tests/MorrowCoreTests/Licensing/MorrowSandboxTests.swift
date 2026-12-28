import Foundation
import Testing
@testable import MorrowCore

struct MorrowSandboxTests {
    let meetpaw: LicenseConfiguration
    let ridge: LicenseConfiguration

    init() throws {
        meetpaw = try .morrowSandbox()
        ridge = try LicenseConfiguration(businessID: "bus_0NsQ10Q006oAbKycEFpmg", productID: "pdt_0NuPAitW0XquweQCvvAcV")
    }

    @Test func checkoutUsesMeetpawOnly() {
        #expect(meetpaw.businessID == "bus_0NscM8t9zLaOUIOTpG2vh")
        #expect(meetpaw.checkoutURL.absoluteString == "https://test.checkout.dodopayments.com/buy/pdt_0NscQ4OA1MLmPBb45MYKV?quantity=1")
        #expect(meetpaw.environment == "test_mode")
        #expect(LicenseConfiguration.priceCents == 900)
    }

    @Test func onlyMeetpawCanUnlockAnArchivedGrant() throws {
        for business in [ridge.businessID, meetpaw.businessID, "bus_other"] {
            for product in [ridge.productID, meetpaw.productID, "pdt_other"] {
                let activation = LicenseActivation(businessID: business, productID: product, licenseID: "lic", instanceID: "instance")
                for stored in [meetpaw, ridge] {
                    let grant = LicenseGrant(key: try LicenseKey("test-key"), activation: activation, configuration: stored,
                                             lastSuccess: .now, observed: LicenseClockSample(wall: .now, uptime: 100))
                    let archive = try JSONEncoder().encode(LicenseJournal.grant(grant, .verified))
                    guard case .grant(let restored, .verified) = try JSONDecoder().decode(LicenseJournal.self, from: archive) else {
                        Issue.record("Stored grants must remain readable for explicit deactivation")
                        return
                    }
                    let accepted = stored == meetpaw && business == meetpaw.businessID && product == meetpaw.productID
                    #expect(meetpaw.accepts(restored) == accepted)
                }
            }
        }
    }

    private func archivedGrant() throws -> LicenseGrant {
        let archive = Data("""
        {"grant":{"_0":{
          "key":"test-key",
          "activation":{"businessID":"bus_0NscM8t9zLaOUIOTpG2vh","productID":"pdt_0NscQ4OA1MLmPBb45MYKV",
                        "licenseID":"lic_original","instanceID":"instance_original"},
          "configuration":{"businessID":"bus_0NscM8t9zLaOUIOTpG2vh","productID":"pdt_0NscQ4OA1MLmPBb45MYKV","environment":"test_mode"},
          "lastSuccess":812000000,"observed":{"wall":812000000,"uptime":100}
        },"_1":"verified"}}
        """.utf8)
        guard case .grant(let grant, .verified) = try JSONDecoder().decode(LicenseJournal.self, from: archive) else {
            throw LicenseFailure.storage
        }
        return grant
    }

    @Test func archivedMeetpawActivationRetainsOriginalInstanceAndDeadline() throws {
        let grant = try archivedGrant()
        #expect(meetpaw.accepts(grant))
        #expect(grant.configuration == meetpaw)
        #expect(grant.activation.instanceID == "instance_original")
        #expect(grant.activation.licenseID == "lic_original")
        let lastCheck = try #require(grant.lastSuccess)
        #expect(lastCheck.timeIntervalSinceReferenceDate + LicenseConfiguration.offlineGrace == 814592000)
    }

    @Test(arguments: [-1.0, 0, 1])
    func offlineGraceEndsEvenWhenValidationStartedBeforeTheDeadline(_ offset: TimeInterval) throws {
        var grant = try archivedGrant()
        let lastCheck = try #require(grant.lastSuccess)
        let deadline = lastCheck.addingTimeInterval(LicenseConfiguration.offlineGrace)
        let started = LicenseClockSample(wall: deadline.addingTimeInterval(-5), uptime: 120)
        let finished = LicenseClockSample(wall: deadline.addingTimeInterval(offset), uptime: 125 + offset)
        let result = grant.recordFailedValidation(.network, previous: .verified, started: started, finished: finished)
        #expect(result.state == (offset < 0 ? .verified : .needsValidation))
        #expect(result.failure == (offset < 0 ? .network : .verificationRequired))
        #expect(grant.lastSuccess == lastCheck)
        if offset < 0 { #expect(grant.observed == finished) }
    }

    @Test func clockRollbackDuringValidationRequiresAnOnlineCheck() throws {
        var grant = try archivedGrant()
        let lastCheck = try #require(grant.lastSuccess)
        let started = LicenseClockSample(wall: lastCheck.addingTimeInterval(3600), uptime: 200)
        let finished = LicenseClockSample(wall: lastCheck.addingTimeInterval(1800), uptime: 220)
        let result = grant.recordFailedValidation(.network, previous: .verified, started: started, finished: finished)
        #expect(result.state == .needsValidation)
        #expect(result.failure == .clockRollback)
    }

    @Test(arguments: [LicenseFailure.network, .unavailable, .malformedResponse])
    func invalidGrantStaysInvalidAfterRestartAndFailedRetry(_ failure: LicenseFailure) throws {
        var grant = try archivedGrant()
        let sample = grant.observed
        let rejection = grant.recordFailedValidation(.invalidKey, previous: .verified, started: sample, finished: sample)
        let archive = try JSONEncoder().encode(LicenseJournal.grant(grant, rejection.state))
        guard case .grant(var restored, let state) = try JSONDecoder().decode(LicenseJournal.self, from: archive) else {
            Issue.record("Lost activation after rejection")
            return
        }
        let result = restored.recordFailedValidation(failure, previous: state, started: sample, finished: sample)
        #expect(result.state == .invalid)
        #expect(result.failure == .invalidKey)
        #expect(restored.activation == grant.activation)
    }
}
