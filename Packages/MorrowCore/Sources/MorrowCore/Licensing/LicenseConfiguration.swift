import Foundation

/// The sandbox product and business that can grant access to this build.
public struct LicenseConfiguration: Codable, Equatable, Sendable {
    public let businessID: String
    public let productID: String
    public let environment: String
    public static let priceCents = 900
    public static let activationLimit = 2
    public static let offlineGrace: TimeInterval = 30 * 86400
    public static let validationInterval: TimeInterval = 6 * 3600

    public static func morrowSandbox() throws -> Self {
        try Self(businessID: "bus_0NsQ10Q006oAbKycEFpmg", productID: "pdt_0NuPAitW0XquweQCvvAcV")
    }

    static func legacyMeetpawSandbox() throws -> Self {
        try Self(businessID: "bus_0NscM8t9zLaOUIOTpG2vh", productID: "pdt_0NscQ4OA1MLmPBb45MYKV")
    }

    func binding(for activation: LicenseActivation) -> Self? {
        if activation.belongs(to: self) { return self }
        guard self == (try? Self.morrowSandbox()),
              let meetpaw = try? Self.legacyMeetpawSandbox(),
              activation.belongs(to: meetpaw) else { return nil }
        return meetpaw
    }

    func accepts(_ grant: LicenseGrant) -> Bool {
        binding(for: grant.activation) == grant.configuration
    }

    public init(businessID: String, productID: String, environment: String = "test_mode") throws {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "_-"))
        guard environment == "test_mode", [businessID, productID].allSatisfy({ !$0.isEmpty && $0.count <= 128 && $0.unicodeScalars.allSatisfy(allowed.contains) }) else { throw LicenseFailure.configuration }
        self.businessID = businessID; self.productID = productID; self.environment = environment
    }
    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(businessID: values.decode(String.self, forKey: .businessID), productID: values.decode(String.self, forKey: .productID), environment: values.decode(String.self, forKey: .environment))
    }
    public var checkoutURL: URL {
        URL(string: "https://test.checkout.dodopayments.com/buy/" + productID + "?quantity=1")!
    }
}
