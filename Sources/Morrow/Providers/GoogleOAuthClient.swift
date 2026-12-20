import AppKit
@preconcurrency import AppAuth
import MorrowCore

@MainActor
protocol GoogleAuthorizing: GoogleConnectionClient {
    func authorize(scopes: Set<String>, loginHint: String?) async throws -> ProviderTokens
    func cancel()
}

@MainActor
final class GoogleOAuthClient: GoogleAuthorizing {
    #if DEBUG
    private let credentials: any CredentialStore
    #else
    static let bundledClient: GoogleDesktopConfiguration? = {
        guard let url = Bundle.main.url(forResource: "GoogleDesktop", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return nil }
        return try? GoogleDesktopConfiguration.parse(data)
    }()
    #endif
    private let api = GoogleCalendarConnectionAPI()
    private var listener: OIDRedirectHTTPHandler?
    private var authorization: (any OIDExternalUserAgentSession)?
    private var timeout: Task<Void, Never>?
    private var continuation: CheckedContinuation<ProviderTokens, Error>?
    private var attempt: UUID?
    private let configuration = OIDServiceConfiguration(authorizationEndpoint: URL(string: "https://accounts.google.com/o/oauth2/v2/auth")!, tokenEndpoint: URL(string: "https://oauth2.googleapis.com/token")!)

    #if DEBUG
    init(credentials: any CredentialStore) { self.credentials = credentials }
    #endif

    private func desktopClient() async throws -> GoogleDesktopConfiguration {
        #if DEBUG
        guard let data = try await credentials.read(GoogleDesktopConfiguration.credentialReference),
              let client = try? JSONDecoder().decode(GoogleDesktopConfiguration.self, from: data) else { throw ProviderError.configuration }
        #else
        guard let client = Self.bundledClient else { throw ProviderError.configuration }
        #endif
        return client
    }

    func authorize(scopes: Set<String>, loginHint: String?) async throws -> ProviderTokens {
        guard attempt == nil else { throw ProviderError.stale }
        let id = UUID(); attempt = id
        let client: GoogleDesktopConfiguration
        do { client = try await desktopClient(); try Task.checkCancellation() }
        catch { if attempt == id { attempt = nil }; throw error }
        guard attempt == id else { throw ProviderError.cancelled }
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                self.continuation = continuation
                do {
                    let returnPage = GoogleReturnPage(bundle: .main)
                    let listener = OIDRedirectHTTPHandler(successURL: returnPage?.url)
                    var listenerError: NSError?
                    let redirect = listener.startHTTPListener(&listenerError)
                    guard listenerError == nil else { throw ProviderError.invalidResponse }
                    self.listener = listener
                    var parameters = ["access_type": "offline", "prompt": "consent select_account"]
                    if let loginHint { parameters["login_hint"] = loginHint }
                    let request = OIDAuthorizationRequest(configuration: configuration, clientId: client.clientID,
                        clientSecret: client.clientSecret, scopes: scopes.sorted(), redirectURL: redirect,
                        responseType: OIDResponseTypeCode, additionalParameters: parameters)
                    authorization = OIDAuthorizationService.present(request, externalUserAgent: SystemBrowserOAuthAgent()) { [weak self] response, error in
                        MainActor.assumeIsolated {
                            guard let self, self.attempt == id else {
                                returnPage?.stop()
                                return
                            }
                            returnPage?.complete(approved: error == nil && response?.authorizationCode?.isEmpty == false)
                            NSApp.activate()
                            if let response, let exchange = response.tokenExchangeRequest() {
                                OIDAuthorizationService.perform(exchange) { [weak self] tokens, error in
                                    MainActor.assumeIsolated {
                                        guard let self, self.attempt == id else { return }
                                        if let error { self.finish(id, result: .failure(Self.safe(error))); return }
                                        do { self.finish(id, result: .success(try self.convert(tokens, previous: nil, fallbackScopes: scopes))) }
                                        catch { self.finish(id, result: .failure(Self.safe(error))) }
                                    }
                                }
                            } else { self.finish(id, result: .failure(Self.safe(error))) }
                        }
                    }
                    listener.currentAuthorizationFlow = authorization
                    timeout = Task { [weak self] in
                        do { try await Task.sleep(for: .seconds(180)) } catch { return }
                        self?.finish(id, result: .failure(ProviderError.timedOut))
                    }
                } catch { finish(id, result: .failure(ProviderError.invalidResponse)) }
            }
        } onCancel: { Task { @MainActor [weak self] in self?.finish(id, result: .failure(ProviderError.cancelled)) } }
    }

    func cancel() { if let attempt { finish(attempt, result: .failure(ProviderError.cancelled)) } }

    private func finish(_ id: UUID, result: Result<ProviderTokens, Error>) {
        guard attempt == id else { return }
        attempt = nil
        let saved = continuation; continuation = nil
        timeout?.cancel(); timeout = nil
        authorization?.cancel(); authorization = nil
        listener?.cancelHTTPListener(); listener = nil
        saved?.resume(with: result)
    }

    func refresh(_ tokens: ProviderTokens) async throws -> ProviderTokens {
        let client = try await desktopClient()
        let request = OIDTokenRequest(configuration: configuration, grantType: OIDGrantTypeRefreshToken, authorizationCode: nil,
            redirectURL: nil, clientID: client.clientID, clientSecret: client.clientSecret, scopes: nil,
            refreshToken: tokens.refreshToken, codeVerifier: nil, additionalParameters: nil)
        return try await withCheckedThrowingContinuation { continuation in
            OIDAuthorizationService.perform(request) { response, error in
                MainActor.assumeIsolated {
                    if let error { continuation.resume(throwing: Self.safe(error)); return }
                    do { continuation.resume(returning: try self.convert(response, previous: tokens, fallbackScopes: tokens.scopes)) }
                    catch { continuation.resume(throwing: Self.safe(error)) }
                }
            }
        }
    }

    private func convert(_ response: OIDTokenResponse?, previous: ProviderTokens?, fallbackScopes: Set<String>) throws -> ProviderTokens {
        guard let response, let access = response.accessToken, let expiry = response.accessTokenExpirationDate,
              response.tokenType?.lowercased() == "bearer" else { throw ProviderError.revoked }
        let scopes = response.scope.map { Set($0.split(separator: " ").map(String.init)) } ?? fallbackScopes
        return ProviderTokens(accessToken: access, refreshToken: response.refreshToken ?? previous?.refreshToken ?? "", expiresAt: expiry, scopes: scopes)
    }

    private static func safe(_ error: Error?) -> ProviderError {
        if let error = error as? ProviderError { return error }
        let error = error as NSError?
        if error?.domain == NSURLErrorDomain { return .offline }
        if error?.domain == OIDOAuthTokenErrorDomain { return .revoked }
        if error?.domain == OIDOAuthAuthorizationErrorDomain { return .denied }
        return .invalidResponse
    }
    nonisolated func inspect(accessToken: String) async throws -> ProviderProfile { try await api.inspect(accessToken: accessToken) }
    nonisolated func revoke(token: String) async throws { try await api.revoke(token: token) }
}

@MainActor
private final class SystemBrowserOAuthAgent: NSObject, @preconcurrency OIDExternalUserAgent {
    func present(_ request: any OIDExternalUserAgentRequest, session: any OIDExternalUserAgentSession) -> Bool {
        NSWorkspace.shared.open(request.externalUserAgentRequestURL())
    }
    func dismiss(animated: Bool, completion: @escaping () -> Void) { completion() }
}
