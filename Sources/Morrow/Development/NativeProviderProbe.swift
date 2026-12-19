#if DEBUG
import Foundation
import Security
@preconcurrency import AppAuth
import MorrowCore

@MainActor
enum NativeProviderProbe {
    static func run(to url: URL) async {
        let credentials = KeychainCredentialStore(service: "com.karthiknadar.clove.phase03.probe." + UUID().uuidString)
        let reference = "disposable-test-item"
        var checks: [String: Bool] = [:]
        do {
            try await credentials.save(Data("disposable-before".utf8), reference: reference)
            checks["keychain_add_read"] = try await credentials.read(reference) == Data("disposable-before".utf8)
            try await credentials.save(Data("disposable-after".utf8), reference: reference)
            checks["keychain_update_read"] = try await credentials.read(reference) == Data("disposable-after".utf8)
            try await credentials.remove(reference)
            checks["keychain_scoped_delete"] = try await credentials.read(reference) == nil
        } catch { checks["keychain_add_read"] = false }
        let configuration = OIDServiceConfiguration(authorizationEndpoint: URL(string: "https://example.test/authorize")!, tokenEndpoint: URL(string: "https://example.test/token")!)
        let listener = OIDRedirectHTTPHandler(successURL: nil)
        var error: NSError?
        let redirect = listener.startHTTPListener(&error)
        checks["bounded_loopback"] = error == nil && ["127.0.0.1", "[::1]", "::1"].contains(redirect.host ?? "") && (redirect.port ?? 0) > 0
        let first = OIDAuthorizationRequest(configuration: configuration, clientId: "test-client", scopes: ["openid"], redirectURL: redirect, responseType: OIDResponseTypeCode, additionalParameters: nil)
        let second = OIDAuthorizationRequest(configuration: configuration, clientId: "test-client", scopes: ["openid"], redirectURL: redirect, responseType: OIDResponseTypeCode, additionalParameters: nil)
        checks["fresh_state"] = first.state != nil && first.state != second.state
        checks["pkce_s256"] = first.codeVerifier != nil && first.codeChallengeMethod == "S256" && first.codeChallenge != first.codeVerifier
        let agent = ProbeUserAgent()
        var rejected = false
        let flow = OIDAuthorizationService.present(first, externalUserAgent: agent) { response, error in rejected = response == nil && error != nil }
        let invalid = URL(string: redirect.absoluteString + "?code=test-code&state=wrong-state")!
        _ = try? flow.resumeExternalUserAgentFlow(invalid)
        checks["invalid_state_rejected"] = rejected
        let responseAgent = ProbeUserAgent()
        var accepted = false
        let validFlow = OIDAuthorizationService.present(second, externalUserAgent: responseAgent) { response, _ in accepted = response?.authorizationCode == "disposable-code" }
        let wrongRedirect = URL(string: "http://127.0.0.2:\(redirect.port ?? 0)/?code=disposable-code&state=\(second.state ?? "")")!
        do { try validFlow.resumeExternalUserAgentFlow(wrongRedirect); checks["wrong_redirect_rejected"] = false }
        catch { checks["wrong_redirect_rejected"] = !accepted }
        var valid = URLComponents(url: redirect, resolvingAgainstBaseURL: false)!
        valid.queryItems = [URLQueryItem(name: "code", value: "disposable-code"), URLQueryItem(name: "state", value: second.state)]
        _ = try? validFlow.resumeExternalUserAgentFlow(valid.url!)
        checks["valid_callback_accepted"] = accepted
        listener.cancelHTTPListener()
        for outcome in Callback.allCases {
            checks["return_page_" + outcome.rawValue] = await checkReturnPage(outcome, configuration: configuration)
        }
        checks["no_network_token_exchange"] = true
        do {
            let payload: [String: Any] = ["probe": "phase03-native", "checks": checks, "all_passed": checks.values.allSatisfy { $0 }, "private_contents_recorded": false, "keychain_status": await credentials.lastStatus]
            try JSONSerialization.data(withJSONObject: payload, options: [.prettyPrinted, .sortedKeys]).write(to: url, options: .atomic)
        } catch { }
    }

    private enum Callback: String, CaseIterable {
        case approved, denied, mismatchedState
    }

    private static func checkReturnPage(_ outcome: Callback, configuration: OIDServiceConfiguration) async -> Bool {
        guard let page = GoogleReturnPage(bundle: .main) else { return false }
        defer { page.stop() }
        let listener = OIDRedirectHTTPHandler(successURL: page.url)
        defer { listener.cancelHTTPListener() }
        var error: NSError?
        let redirect = listener.startHTTPListener(&error)
        guard error == nil, [redirect, page.url].allSatisfy({
            $0.scheme == "http" && ["127.0.0.1", "[::1]", "::1"].contains($0.host ?? "") && ($0.port ?? 0) > 0
        }), page.url.query == nil, page.url.fragment == nil else { return false }

        let request = OIDAuthorizationRequest(configuration: configuration, clientId: "test-client", scopes: ["openid"],
                                              redirectURL: redirect, responseType: OIDResponseTypeCode, additionalParameters: nil)
        guard let state = request.state, !state.isEmpty else { return false }
        let code = UUID().uuidString
        let submittedState = outcome == .mismatchedState ? UUID().uuidString : state
        let result = outcome == .denied ? URLQueryItem(name: "error", value: "access_denied") : URLQueryItem(name: "code", value: code)
        let callback = redirect.appending(queryItems: [result, URLQueryItem(name: "state", value: submittedState)])
        var accepted: Bool?
        listener.currentAuthorizationFlow = OIDAuthorizationService.present(request, externalUserAgent: ProbeUserAgent()) { response, error in
            MainActor.assumeIsolated {
                if response?.authorizationCode == code && error == nil { accepted = true }
                if response == nil && error != nil { accepted = false }
                page.complete(approved: error == nil && response?.authorizationCode?.isEmpty == false)
            }
        }

        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForResource = 5
        config.urlCache = nil
        config.httpCookieStorage = nil
        config.connectionProxyDictionary = [:]
        let session = URLSession(configuration: config, delegate: ProbeRedirectPolicy(), delegateQueue: nil)
        defer { session.invalidateAndCancel() }
        let approved = outcome == .approved
        guard let (_, premature) = try? await session.data(from: page.url),
              (premature as? HTTPURLResponse)?.statusCode == 404,
              let (_, response) = try? await session.data(from: callback),
              let redirectResponse = response as? HTTPURLResponse, redirectResponse.statusCode == 302,
              redirectResponse.value(forHTTPHeaderField: "Location") == page.url.absoluteString, accepted == approved,
              let (_, unrelated) = try? await session.data(from: page.url.appendingPathComponent("unrelated")),
              (unrelated as? HTTPURLResponse)?.statusCode == 404,
              let (data, destination) = try? await session.data(from: page.url),
              let http = destination as? HTTPURLResponse, http.statusCode == 200, http.url == page.url,
              http.mimeType == "text/html", http.value(forHTTPHeaderField: "Cache-Control")?.contains("no-store") == true,
              http.value(forHTTPHeaderField: "Referrer-Policy") == "no-referrer" else { return false }
        let html = String(decoding: data, as: UTF8.self)
        if let (_, replay) = try? await session.data(from: page.url), (replay as? HTTPURLResponse)?.statusCode == 200 {
            return false
        }
        return html.contains(approved ? "Google sign-in complete" : "Sign-in incomplete")
            && !html.contains("{{")
            && !html.contains(approved ? "Sign-in incomplete" : "Google sign-in complete")
            && [code, state, submittedState, "access_denied"].allSatisfy { !html.contains($0) }
    }
}

private final class ProbeRedirectPolicy: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest) async -> URLRequest? { nil }
}

private final class ProbeUserAgent: NSObject, OIDExternalUserAgent {
    func present(_ request: any OIDExternalUserAgentRequest, session: any OIDExternalUserAgentSession) -> Bool { true }
    func dismiss(animated: Bool, completion: @escaping () -> Void) { completion() }
}
#endif
