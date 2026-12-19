import Foundation

/// A user-confirmed association, never inferred from names or event titles.
public struct GoogleCalendarAssociation: Codable, Equatable, Identifiable, Sendable {
    public let localSourceID: String
    public let localCalendarID: String
    public let connectionID: String
    public let googleCalendarID: String
    public var id: String { localSourceID + ":" + localCalendarID }
    public init(localSourceID: String, localCalendarID: String, connectionID: String, googleCalendarID: String) {
        self.localSourceID = localSourceID; self.localCalendarID = localCalendarID; self.connectionID = connectionID; self.googleCalendarID = googleCalendarID
    }
}
