import Foundation

/// Activation identity returned by the public Dodo endpoint. Customer fields are discarded.
public struct LicenseActivation: Codable, Equatable, Sendable {
    public let businessID: String
    public let productID: String
    public let licenseID: String
    public let instanceID: String
    public init(businessID: String, productID: String, licenseID: String, instanceID: String) {
        self.businessID = businessID; self.productID = productID; self.licenseID = licenseID; self.instanceID = instanceID
    }
    func belongs(to configuration: LicenseConfiguration) -> Bool { businessID == configuration.businessID && productID == configuration.productID && !licenseID.isEmpty && !instanceID.isEmpty }
}
