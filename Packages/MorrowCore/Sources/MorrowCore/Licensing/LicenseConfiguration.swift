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
        try Self(businessID: "bus_0NscM8t9zLaOUIOTpG2vh", productID: "pdt_0NscQ4OA1MLmPBb45MYKV")
    }

    func accepts(_ grant: LicenseGrant) -> Bool {
        grant.configuration == self && grant.activation.belongs(to: self)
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
