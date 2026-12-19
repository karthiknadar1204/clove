import Foundation

/// An injectable HTTP boundary for public Dodo license requests.
public protocol LicenseHTTPTransport: Sendable {
    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse)
}

private final class LicenseRedirectPolicy: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest) async -> URLRequest? { nil }
}

/// Ephemeral, cookie-free transport that never redirects a license request.
public struct LicenseURLSessionTransport: LicenseHTTPTransport {
    private let session: URLSession
    public init() {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpCookieStorage = nil; configuration.urlCache = nil
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        configuration.timeoutIntervalForRequest = 20; configuration.timeoutIntervalForResource = 30
        session = URLSession(configuration: configuration, delegate: LicenseRedirectPolicy(), delegateQueue: nil)
    }
    public func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let (data, response) = try await session.data(for: request)
        guard let response = response as? HTTPURLResponse, data.count <= 65536 else { throw LicenseFailure.malformedResponse }
        return (data, response)
    }
}

/// Calls only Dodo's public test-mode license endpoints, without merchant credentials.
public struct DodoLicenseClient: LicenseService {
    private let transport: any LicenseHTTPTransport
    public init(transport: any LicenseHTTPTransport = LicenseURLSessionTransport()) { self.transport = transport }

    public func activate(_ key: LicenseKey, name: String) async throws -> LicenseActivation {
        let data = try await request("activate", body: ["license_key": key.value, "name": name])
        struct Response: Decodable {
            struct Product: Decodable { let product_id: String }
            let business_id: String
            let product: Product?
            let license_key_id: String
            let id: String
        }
        guard let result = try? JSONDecoder().decode(Response.self, from: data),
              !result.business_id.isEmpty, !result.id.isEmpty, !result.license_key_id.isEmpty else { throw LicenseFailure.malformedResponse }
        return LicenseActivation(businessID: result.business_id, productID: result.product?.product_id ?? "", licenseID: result.license_key_id, instanceID: result.id)
    }
    public func validate(_ key: LicenseKey, instanceID: String) async throws -> Bool {
        let data = try await request("validate", body: ["license_key": key.value, "license_key_instance_id": instanceID])
        struct Response: Decodable { let valid: Bool }
        guard let response = try? JSONDecoder().decode(Response.self, from: data) else { throw LicenseFailure.malformedResponse }
        return response.valid
    }
    public func deactivate(_ key: LicenseKey, instanceID: String) async throws {
        _ = try await request("deactivate", body: ["license_key": key.value, "license_key_instance_id": instanceID])
    }
    private func request(_ action: String, body: [String: String]) async throws -> Data {
        guard let url = URL(string: "https://test.dodopayments.com/licenses/" + action) else { throw LicenseFailure.configuration }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.httpBody = try JSONEncoder().encode(body)
        let data: Data, response: HTTPURLResponse
        do { (data, response) = try await transport.send(request) }
        catch let failure as LicenseFailure { throw failure }
        catch let error as URLError {
            switch error.code {
            case .notConnectedToInternet, .networkConnectionLost, .timedOut, .cannotFindHost, .cannotConnectToHost, .dnsLookupFailed: throw LicenseFailure.network
            case .cancelled: throw LicenseFailure.canceled
            default: throw LicenseFailure.unavailable
            }
        }
        catch { throw LicenseFailure.unavailable }
        guard response.url?.scheme == "https", response.url?.host == "test.dodopayments.com", response.url?.path == url.path, data.count <= 65536 else { throw LicenseFailure.malformedResponse }
        if (200...299).contains(response.statusCode) { return data }
        struct APIError: Decodable { let code: String? }
        let code = (try? JSONDecoder().decode(APIError.self, from: data))?.code
        if response.statusCode == 403, code == "INACTIVE_LICENSE_KEY" { throw LicenseFailure.invalidKey }
        let message = String(data: data, encoding: .utf8)?.lowercased() ?? ""
        if response.statusCode == 422 && message.contains("activation") && message.contains("limit") { throw LicenseFailure.deviceLimit }
        if [400, 404, 422].contains(response.statusCode) { throw LicenseFailure.invalidKey }
        throw LicenseFailure.unavailable
    }
}
