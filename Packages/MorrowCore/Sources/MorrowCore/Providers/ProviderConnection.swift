import Foundation

public enum ConnectionHealth: String, Codable, Sendable {
    case ready, reconnect, missingPermission, temporarilyUnavailable, keychainUnavailable, disconnected
}

public struct ProviderConnection: Codable, Identifiable, Equatable, Sendable {
    public let id: String
    public let subject: String
    public var revision: String
    public var email: String
    public var credentialReference: String
    public var scopes: Set<String>
    public var calendars: [ProviderCalendar]
    public var selectedCalendarIDs: Set<String>
    public var health: ConnectionHealth
    public var lastChecked: Date?
    public var isActive: Bool { health != .disconnected }
    public var requiresReauthorization: Bool {
        switch health {
        case .reconnect, .missingPermission, .disconnected: true
        case .ready, .temporarilyUnavailable, .keychainUnavailable: false
        }
    }
    public init(id: String = UUID().uuidString, subject: String, email: String, credentialReference: String, scopes: Set<String>, calendars: [ProviderCalendar], selectedCalendarIDs: Set<String>, health: ConnectionHealth = .ready, lastChecked: Date? = nil) {
        self.id = id; self.revision = UUID().uuidString; self.subject = subject; self.email = email; self.credentialReference = credentialReference
        self.scopes = scopes; self.calendars = calendars; self.selectedCalendarIDs = selectedCalendarIDs
        self.health = health; self.lastChecked = lastChecked
    }

    mutating func refresh(profile: ProviderProfile, grantedScopes: Set<String>, checkedAt: Date) throws {
        guard profile.subject == subject else { throw ProviderError.wrongAccount }
        email = profile.email
        scopes = grantedScopes
        calendars = profile.calendars
        selectedCalendarIDs.formIntersection(calendars.map(\.id))
        health = .ready
        lastChecked = checkedAt
    }

    mutating func recordCheckFailure(_ error: ProviderError) {
        guard isActive else { return }
        health = switch error {
        case .revoked, .wrongAccount: .reconnect
        case .missingPermission: .missingPermission
        case _ where requiresReauthorization: health
        case .keychain, .signing: .keychainUnavailable
        default: .temporarilyUnavailable
        }
    }
}

public struct ProviderCalendar: Codable, Identifiable, Equatable, Sendable {
    public let id: String
    public let name: String
    public let accessRole: String?
    public let timeZoneID: String?
    public let supportsMeet: Bool?
    public init(id: String, name: String, accessRole: String? = nil, timeZoneID: String? = nil, supportsMeet: Bool? = nil) {
        self.id = id; self.name = name; self.accessRole = accessRole; self.timeZoneID = timeZoneID; self.supportsMeet = supportsMeet
    }
}

public struct ProviderTokens: Codable, Sendable, CustomStringConvertible, CustomDebugStringConvertible {
    public let accessToken: String
    public let refreshToken: String
    public let expiresAt: Date
    public let scopes: Set<String>
    public init(accessToken: String, refreshToken: String, expiresAt: Date, scopes: Set<String>) {
        self.accessToken = accessToken; self.refreshToken = refreshToken; self.expiresAt = expiresAt; self.scopes = scopes
    }
    public var description: String { "ProviderTokens(<redacted>)" }
    public var debugDescription: String { description }
}

public struct ProviderProfile: Sendable {
    public let subject: String
    public let email: String
    public let calendars: [ProviderCalendar]
    public init(subject: String, email: String, calendars: [ProviderCalendar]) {
        self.subject = subject; self.email = email; self.calendars = calendars
    }
}

public enum GoogleScopes {
    public static let calendarList = "https://www.googleapis.com/auth/calendar.calendarlist.readonly"
    public static let events = "https://www.googleapis.com/auth/calendar.events.readonly"
    public static let meetCreation = "https://www.googleapis.com/auth/meetings.space.created"
    public static let ownedEvents = "https://www.googleapis.com/auth/calendar.events.owned"
    public static let required: Set<String> = ["openid", "email", calendarList, events]
    public static func permitsRead(_ scopes: Set<String>) -> Bool {
        scopes.contains(calendarList) && scopes.contains(events)
    }
}

public enum ProviderError: String, Error, Sendable, CustomStringConvertible {
    case cancelled, timedOut, invalidResponse, denied, missingPermission, revoked, offline, keychain, signing, configuration, wrongAccount, alreadyConnected, stale, storage
    case cursorExpired, notFound, conflict, changedEvent, quota, invalidEvent, unsupported, unknownOutcome
    public var description: String { "ProviderError(\(rawValue))" }
    public var message: String {
        switch self {
        case .cancelled: "Connection cancelled. Your other connections are unchanged."
        case .timedOut: "Google did not return in time. Try connecting again."
        case .invalidResponse: "Google’s response could not be verified. Start a new connection."
        case .denied: "Google access was declined. You can try again whenever you’re ready."
        case .missingPermission: "Google did not allow this capability. Check the granted permissions and any Workspace restrictions. Other connections are kept."
        case .revoked: "Google access has expired or was revoked. Reconnect this account."
        case .offline: "Google is unavailable. Your saved information is kept; try again when online."
        case .keychain: "Keychain is unavailable. Unlock this Mac and try again. No credentials were reset."
        case .signing: "Morrow could not save your Google connection in Keychain. Contact support for help."
        #if DEBUG
        case .configuration: "Import Morrow’s Desktop OAuth client JSON to prepare this development build."
        #else
        case .configuration: "Google connections are unavailable in this build. Contact Morrow support or use Apple Calendar."
        #endif
        case .wrongAccount: "This is a different Google account. Choose the original account to reconnect, or add a separate connection."
        case .alreadyConnected: "This Google account is already connected. Use its Reconnect action instead."
        case .stale: "This connection changed while Google was responding. Start again."
        case .storage: "The connection could not be saved. Your existing local data is kept."
        case .cursorExpired: "Google requires a fresh calendar sync. The last good snapshot is kept until it succeeds."
        case .notFound: "Google could not find this event. Your draft is kept."
        case .conflict: "This event identifier already exists. Check the existing operation before trying again."
        case .changedEvent: "The event changed at Google. Reload it before editing; your draft is kept."
        case .quota: "Google is limiting requests. Wait before trying again; saved information is kept."
        case .invalidEvent: "Check the title, dates, calendar, time zone, and guest addresses before continuing."
        case .unsupported: "This calendar or event does not support this operation in this version."
        case .unknownOutcome: "Google may have completed the operation, but its result was interrupted. Check the saved operation before creating anything again."
        }
    }
}

public protocol CredentialStore: Sendable {
    func read(_ reference: String) async throws -> Data?
    func save(_ data: Data, reference: String) async throws
    func remove(_ reference: String) async throws
}

public protocol GoogleConnectionClient: Sendable {
    func refresh(_ tokens: ProviderTokens) async throws -> ProviderTokens
    func inspect(accessToken: String) async throws -> ProviderProfile
    func revoke(token: String) async throws
}
