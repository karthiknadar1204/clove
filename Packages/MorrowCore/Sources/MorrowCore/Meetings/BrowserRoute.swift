import Foundation

public enum BrowserRoute: Codable, Hashable, Sendable {
    case systemDefault
    case application(bundleID: String)
    case chromeProfile(directory: String)

    public var isValid: Bool {
        switch self {
        case .systemDefault: true
        case .application(let id): ["com.apple.Safari", "com.google.Chrome"].contains(id)
        case .chromeProfile(let directory): Self.validChromeDirectory(directory)
        }
    }
    public static func validChromeDirectory(_ value: String) -> Bool {
        value == "Default" || value.range(of: #"^Profile [0-9]{1,5}$"#, options: .regularExpression) != nil
    }
}

public struct BrowserOption: Identifiable, Hashable, Sendable {
    public let route: BrowserRoute
    public let name: String
    public var id: BrowserRoute { route }
    public init(route: BrowserRoute, name: String) { self.route = route; self.name = name }
}

public enum LinkOpeningError: Error, Sendable {
    case unsafeURL, unavailableDestination, failedToOpen
    public var message: String {
        switch self {
        case .unsafeURL: "This link cannot be opened. Use a valid HTTPS address."
        case .unavailableDestination: "The chosen browser or profile is unavailable. Choose another destination or use your default browser."
        case .failedToOpen: "macOS could not open this link. Copy it or try your default browser."
        }
    }
}

@MainActor
public protocol BrowserLaunching: AnyObject {
    func open(_ link: MeetingURL, route: BrowserRoute) async throws
}
