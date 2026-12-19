import Foundation

public struct MeetLinkRule: Codable, Equatable, Identifiable, Sendable {
    public let id: String
    public let pathPrefix: String
    public let label: String
    public let route: BrowserRoute
    public init(id: String = UUID().uuidString, pathPrefix: String, label: String, route: BrowserRoute) throws {
        let prefix = pathPrefix.trimmingCharacters(in: .whitespacesAndNewlines)
        let title = label.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty, title.count <= 48, route.isValid,
              prefix == "/" || (try? MeetingURL("https://meet.google.com" + prefix))?.isGoogleMeet == true else { throw LocalDataError.invalidURL }
        self.id = id; self.pathPrefix = prefix; self.label = title; self.route = route
    }
    public func matches(_ link: MeetingURL) -> Bool {
        link.isGoogleMeet && (pathPrefix == "/" || URLComponents(string: link.value)?.path == pathPrefix)
    }
}

public struct MeetingPreferences: Codable, Equatable, Sendable {
    public var defaultRoute: BrowserRoute = .systemDefault
    public var roomRoutes: [String: BrowserRoute] = [:]
    public var eventRoutes: [String: BrowserRoute] = [:]
    public var rules: [MeetLinkRule] = []
    public init() {}
    public func route(for link: MeetingURL, roomID: String? = nil, occurrenceID: String? = nil) -> BrowserRoute {
        if let roomID, let route = roomRoutes[roomID] { return route }
        if let occurrenceID, let route = eventRoutes[occurrenceID] { return route }
        return rules.sorted { $0.pathPrefix.count > $1.pathPrefix.count }.first { $0.matches(link) }?.route ?? defaultRoute
    }
}
