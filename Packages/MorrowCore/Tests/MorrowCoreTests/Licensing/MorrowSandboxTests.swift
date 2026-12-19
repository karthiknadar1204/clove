import Foundation
import Testing
@testable import MorrowCore

struct MorrowSandboxTests {
    let ridge: LicenseConfiguration
    let meetpaw: LicenseConfiguration

    init() throws {
        ridge = try .morrowSandbox()
        meetpaw = try LicenseConfiguration(businessID: "bus_0NscM8t9zLaOUIOTpG2vh", productID: "pdt_0NscQ4OA1MLmPBb45MYKV")
    }

    @Test func checkoutUsesRidgeAndOnlyTheTwoExactPairsAreAccepted() throws {
        #expect(ridge.businessID == "bus_0NsQ10Q006oAbKycEFpmg")
        #expect(ridge.checkoutURL.absoluteString == "https://test.checkout.dodopayments.com/buy/pdt_0NuPAitW0XquweQCvvAcV?quantity=1")
        #expect(ridge.environment == "test_mode")
        #expect(LicenseConfiguration.priceCents == 900)
        for business in [ridge.businessID, meetpaw.businessID, "bus_other"] {
            for product in [ridge.productID, meetpaw.productID, "pdt_other"] {
                let activation = LicenseActivation(businessID: business, productID: product, licenseID: "lic", instanceID: "instance")
                let candidate = try LicenseConfiguration(businessID: business, productID: product)
                let expected = [ridge, meetpaw].first { $0 == candidate }
                #expect(ridge.binding(for: activation) == expected)
            }
        }
    }

    @Test(arguments: [true, false])
    func mismatchedJournalCannotUnlockEvenWhenBothProductsAreSupported(storedAsRidge: Bool) throws {
        let stored = storedAsRidge ? ridge : meetpaw
        let actual = storedAsRidge ? meetpaw : ridge
        let activation = LicenseActivation(businessID: actual.businessID, productID: actual.productID, licenseID: "lic", instanceID: "instance")
        let grant = LicenseGrant(key: try LicenseKey("test-key"), activation: activation, configuration: stored,
                                 lastSuccess: .distantPast, observed: LicenseClockSample(wall: .distantPast, uptime: 100))
        #expect(!ridge.accepts(grant))
    }

    @Test func archivedMeetpawActivationRetainsOriginalInstanceAndDeadline() throws {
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
            Issue.record("The original verified grant is missing")
            return
        }
        #expect(ridge.accepts(grant))
        #expect(ridge.binding(for: grant.activation) == meetpaw)
        #expect(grant.activation.instanceID == "instance_original")
        #expect(grant.activation.licenseID == "lic_original")
        let lastCheck = try #require(grant.lastSuccess)
        #expect(lastCheck.timeIntervalSinceReferenceDate + LicenseConfiguration.offlineGrace == 814592000)
    }
}
