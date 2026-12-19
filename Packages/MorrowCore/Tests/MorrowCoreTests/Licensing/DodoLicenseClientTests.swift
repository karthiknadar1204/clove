import Foundation
import Testing
@testable import MorrowCore

private actor LicenseTransportSpy: LicenseHTTPTransport {
    var requests: [URLRequest] = []
    let response: String
    let status: Int
    let failure: URLError?
    let host: String
    init(_ response: String, status: Int = 200, failure: URLError? = nil, host: String = "test.dodopayments.com") { self.response = response; self.status = status; self.failure = failure; self.host = host }
    func send(_ request: URLRequest) throws -> (Data, HTTPURLResponse) {
        requests.append(request)
        if let failure { throw failure }
        let url = URL(string: "https://" + host + request.url!.path)!
        return (Data(response.utf8), HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: nil)!)
    }
}
struct DodoLicenseClientTests {
    @Test func activationBindsProductAndBusinessWithoutKeepingCustomerFields() async throws {
        let transport = LicenseTransportSpy(#"{"business_id":"bus","product":{"product_id":"pdt"},"license_key_id":"lic","id":"instance","customer":{"email":"discard@example.com"}}"#, status: 201)
        let client = DodoLicenseClient(transport: transport)
        let result = try await client.activate(LicenseKey("fictional-key"), name: "Morrow Mac")
        #expect(result == LicenseActivation(businessID: "bus", productID: "pdt", licenseID: "lic", instanceID: "instance"))
        let request = try #require(await transport.requests.first)
        #expect(request.httpMethod == "POST")
        #expect(request.url?.absoluteString == "https://test.dodopayments.com/licenses/activate")
        #expect(request.value(forHTTPHeaderField: "Authorization") == nil)
        let body = try JSONDecoder().decode([String:String].self, from: #require(request.httpBody))
        #expect(body == ["license_key":"fictional-key", "name":"Morrow Mac"])
        #expect(!String(decoding: try JSONEncoder().encode(result), as: UTF8.self).contains("email"))
    }
    @Test func validationIncludesInstanceAndFalseIsNotANetworkFailure() async throws {
        let transport = LicenseTransportSpy(#"{"valid":false}"#)
        let client = DodoLicenseClient(transport: transport)
        #expect(try await !client.validate(LicenseKey("fictional-key"), instanceID: "instance"))
        let body = try JSONDecoder().decode([String:String].self, from: #require(await transport.requests.first?.httpBody))
        #expect(body["license_key_instance_id"] == "instance")
    }
    @Test func deactivationAcceptsEmptySuccess() async throws {
        let transport = LicenseTransportSpy("")
        try await DodoLicenseClient(transport: transport).deactivate(LicenseKey("fictional-key"), instanceID: "instance")
        #expect(await transport.requests.count == 1)
    }
    @Test(arguments: ["{}", #"{"valid":"true"}"#, "not-json"])
    func malformedResponsesCannotUnlock(_ body: String) async throws {
        let client = DodoLicenseClient(transport: LicenseTransportSpy(body))
        await #expect(throws: LicenseFailure.malformedResponse) { try await client.validate(LicenseKey("fictional-key"), instanceID: "instance") }
    }
    @Test func redirectResponseCannotBeTrusted() async throws {
        let client = DodoLicenseClient(transport: LicenseTransportSpy(#"{"valid":true}"#, host: "example.com"))
        await #expect(throws: LicenseFailure.malformedResponse) { try await client.validate(LicenseKey("fictional-key"), instanceID: "instance") }
    }
    @Test(arguments: [(URLError.Code.notConnectedToInternet, LicenseFailure.network), (.timedOut, .network), (.serverCertificateUntrusted, .unavailable), (.cancelled, .canceled)])
    func onlyConnectionFailuresQualifyAsNetwork(_ item: (URLError.Code, LicenseFailure)) async throws {
        let client = DodoLicenseClient(transport: LicenseTransportSpy("", failure: URLError(item.0)))
        await #expect(throws: item.1) { try await client.validate(LicenseKey("fictional-key"), instanceID: "instance") }
    }
    @Test func disabledLicenseUsesTheObservedDodo403Code() async throws {
        let transport = LicenseTransportSpy(#"{"code":"INACTIVE_LICENSE_KEY","message":"redacted"}"#, status: 403)
        let client = DodoLicenseClient(transport: transport)
        await #expect(throws: LicenseFailure.invalidKey) { try await client.activate(LicenseKey("fictional-key"), name: "Mac") }
    }
    @Test func errorsNeverExposeRawServerBodyOrRetryMutation() async throws {
        let transport = LicenseTransportSpy("private-message fictional-key", status: 500)
        let client = DodoLicenseClient(transport: transport)
        await #expect(throws: LicenseFailure.unavailable) { try await client.activate(LicenseKey("fictional-key"), name: "Mac") }
        #expect(await transport.requests.count == 1)
    }
}
