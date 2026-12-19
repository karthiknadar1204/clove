import Foundation

public enum AttentionActionKind: String, Codable, Sendable { case notification, fullScreen, autoOpen }

public struct AttentionAction: Codable, Equatable, Identifiable, Sendable {
    public var id: String
    public var recordID: String
    public var eventID: String
    public var kind: AttentionActionKind
    public var fireDate: Date
    public var start: Date
    public var end: Date
    public var aliases: Set<String>
    public var countdownDate: Date?
}

public struct AttentionPlan: Equatable, Sendable {
    public var notifications: [AttentionAction] = []
    public var fullScreen: [AttentionAction] = []
    public var autoOpen: [AttentionAction] = []
    public var retainedNotificationIDs = Set<String>()
    public var cancelledNotificationIDs = Set<String>()
    public var nextWake: Date?
    public init() {}
}

public enum AttentionClaimState: String, Codable, Sendable { case pending, enqueued, claimed, delivered, opened, failed, cancelled }

public struct AttentionClaim: Codable, Equatable, Identifiable, Sendable {
    public var id: String
    public var recordID: String
    public var kind: AttentionActionKind
    public var eventStart: Date
    public var fireDate: Date
    public var state: AttentionClaimState
    public var claimedAt: Date?
}

public struct AttentionOccurrenceRecord: Codable, Equatable, Identifiable, Sendable {
    public var id: String
    public var aliases: Set<String>
    public var eventID: String
    public var start: Date
    public var end: Date
    public var createdAt: Date
    public var interactionAt: Date?
    public var snoozedUntil: Date?
    public var dismissed: Bool
    public var muted: Bool
    public var reminder: EventReminder?
}

public struct AttentionManualOpenClaim: Codable, Equatable, Identifiable, Sendable {
    public var id: String
    public var aliases: Set<String>
    public var openedAt: Date
    public var retainUntil: Date
}
