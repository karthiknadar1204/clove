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
        #expect(meetpaw.accepts(grant))
        #expect(grant.configuration == meetpaw)
        #expect(grant.activation.instanceID == "instance_original")
        #expect(grant.activation.licenseID == "lic_original")
        let lastCheck = try #require(grant.lastSuccess)
        #expect(lastCheck.timeIntervalSinceReferenceDate + LicenseConfiguration.offlineGrace == 814592000)
    }
}
