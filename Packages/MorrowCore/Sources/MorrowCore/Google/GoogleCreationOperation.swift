import Foundation

/// Durable write identity. Sending after restart means unknown, never an automatic retry.
public struct GoogleCreationOperation: Codable, Equatable, Identifiable, Sendable {
    public enum Kind: String, Codable, Sendable { case meet, event, edit, delete, conferenceRepair }
    public enum State: String, Codable, Sendable { case sending, unknown, succeeded, failed, abandoned }
    public let id: String
    public let connectionID: String
    public let subject: String
    public let credentialReference: String
    public var kind: Kind
    public var state: State
    public var draft: GoogleEventDraft?
    public var eventID: String?
    public var event: GoogleEventRecord?
    public var meetLink: MeetingURL?
    public var spaceName: String?
    public var failure: String?
    public var invitationRequestAccepted: Bool?
    public var priorInvitationRequestAccepted: Bool?
    public let createdAt: Date
    public init(connection: ProviderConnection, kind: Kind, draft: GoogleEventDraft? = nil, editing: GoogleEventRecord? = nil) {
        id = UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased()
        connectionID = connection.id; subject = connection.subject; credentialReference = connection.credentialReference
        self.kind = kind; state = .sending; self.draft = draft; eventID = editing?.id ?? (kind == .event ? id : nil); event = editing
        meetLink = nil; spaceName = nil; failure = nil; invitationRequestAccepted = nil; createdAt = .now
    }
}
