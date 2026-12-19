import Foundation

public struct CalendarOccurrence: Codable, Identifiable, Equatable, Sendable {
    public let identity: OccurrenceIdentity
    public var title: String
    public var span: EventSpan
    public var location: String
    public var notes: String
    public var links: [MeetingURL]
    public var canEdit: Bool
    public var seriesID: String?
    public var isRecurring: Bool
    public var isCancelled: Bool
    public var externalUID: String?
    public var isBusy: Bool?
    public var reliableIdentity: ProviderOccurrenceIdentity?
    public var id: String { identity.key }
    public init(identity: OccurrenceIdentity, title: String, span: EventSpan, location: String = "", notes: String = "", links: [MeetingURL] = [], canEdit: Bool = false, isRecurring: Bool = false, isCancelled: Bool = false, reliableIdentity: ProviderOccurrenceIdentity? = nil, externalUID: String? = nil, isBusy: Bool? = nil) {
        self.isBusy = isBusy
        self.externalUID = externalUID
        self.identity = identity; self.title = title; self.span = span; self.location = location; self.notes = notes
        self.links = links; self.canEdit = canEdit; self.isRecurring = isRecurring; self.isCancelled = isCancelled; self.reliableIdentity = reliableIdentity
    }
}
