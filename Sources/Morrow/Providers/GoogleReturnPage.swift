import Foundation
import CFNetwork
@preconcurrency import AppAuth

@MainActor
final class GoogleReturnPage: NSObject {
    let url: URL
    private let server: HTTPServer
    private let template: String
    private var content: Data?
    private var expiry: Task<Void, Never>?

    init?(bundle: Bundle) {
        guard let resource = bundle.url(forResource: "GoogleReturn", withExtension: "html"),
              let template = try? String(contentsOf: resource, encoding: .utf8) else { return nil }
        let server = HTTPServer()
        do { try server.start() } catch { return nil }
        let host = server.hasIPv4Socket() ? "127.0.0.1" : "[::1]"
        guard let url = URL(string: "http://\(host):\(server.port())/morrow/\(UUID().uuidString)") else { return nil }
        self.url = url
        self.server = server
        self.template = template
        super.init()
        server.setDelegate(self)
    }

    func complete(approved: Bool) {
        let html = template
            .replacingOccurrences(of: "{{status}}", with: approved ? "approved" : "incomplete")
            .replacingOccurrences(of: "{{heading}}", with: approved ? "Google sign-in complete" : "Sign-in incomplete")
            .replacingOccurrences(of: "{{message}}", with: approved
                ? "Click the Morrow icon in your menu&nbsp;bar to check your connection."
                : "Click the Morrow icon in your menu&nbsp;bar and try connecting Google again.")
        content = Data(html.utf8)
        // The browser follows AppAuth’s redirect after the authorization callback returns.
        expiry = Task { [self] in
            do { try await Task.sleep(for: .seconds(15)) } catch { return }
            stop()
        }
    }

    func stop() {
        content = nil
        expiry?.cancel()
        expiry = nil
        server.setDelegate(nil)
        server.stop()
    }

    @objc(HTTPConnection:didReceiveRequest:)
    func receive(_ connection: HTTPConnection, _ message: HTTPServerRequest) {
        let request = message.request().takeUnretainedValue()
        guard let content,
              CFHTTPMessageCopyRequestMethod(request)?.takeRetainedValue() as String? == "GET",
              let destination = CFHTTPMessageCopyRequestURL(request)?.takeRetainedValue() as URL?,
              destination.absoluteURL == url else {
            reply(to: message, status: 404, body: Data())
            return
        }
        reply(to: message, status: 200, body: content)
        stop()
    }

    private func reply(to message: HTTPServerRequest, status: Int, body: Data) {
        let response = CFHTTPMessageCreateResponse(nil, status, nil, kCFHTTPVersion1_1).takeRetainedValue()
        let headers = [
            "Content-Type": "text/html; charset=utf-8",
            "Content-Length": String(body.count),
            "Cache-Control": "no-store",
            "Connection": "close",
            "Referrer-Policy": "no-referrer",
            "X-Content-Type-Options": "nosniff",
            "Content-Security-Policy": "default-src 'none'; style-src 'unsafe-inline'; img-src data:; frame-ancestors 'none'; base-uri 'none'; form-action 'none'"
        ]
        for (field, value) in headers {
            CFHTTPMessageSetHeaderFieldValue(response, field as CFString, value as CFString)
        }
        CFHTTPMessageSetBody(response, body as CFData)
        message.setResponse(response)
    }
}
