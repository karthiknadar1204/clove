import Foundation

/// Separately requested provider capabilities; none is an app login.
public enum GoogleCapability: String, Codable, Sendable {
    case readCalendar, createMeet, editOwnedEvents
    public var scopes: Set<String> {
        switch self {
        case .readCalendar: GoogleScopes.required
        case .createMeet: [GoogleScopes.meetCreation]
        case .editOwnedEvents: [GoogleScopes.ownedEvents]
        }
    }
    public var explanation: String {
        switch self {
        case .readCalendar: "Read your Google calendar list and events."
        case .createMeet: "Create Google Meet spaces using this account. This does not schedule events or send invitations."
        case .editOwnedEvents: "Create and edit events on Google calendars you own. Guest invitations require a separate review before sending."
        }
    }
}
