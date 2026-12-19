import Foundation

public struct EventReminderIndex: Sendable {
    private struct Key: Hashable {
        let source: String
        let account: String
        let calendar: String
        let event: String
        let instance: String?

        init(_ identity: OccurrenceIdentity, eventID: String, instance: Bool) {
            source = identity.sourceID
            account = identity.accountID
            calendar = identity.calendarID
            event = eventID
            self.instance = instance ? identity.key : nil
        }
    }

    private struct Selection: Sendable {
        let rule: EventReminder?
    }

    private var selections: [Key: Selection] = [:]

    public init() {}

    public mutating func apply(_ operation: GoogleCreationOperation) {
        guard operation.state == .succeeded, [.event, .edit, .delete].contains(operation.kind),
              let draft = operation.draft, let scheduling = draft.scheduling, let id = operation.eventID else { return }
        let identity = OccurrenceIdentity(sourceID: GoogleCalendarIdentity.sourceID(connectionID: operation.connectionID, calendarID: draft.calendarID),
                                          accountID: operation.subject, calendarID: draft.calendarID,
                                          providerEventID: id, originalStart: draft.start)
        let key = Key(identity, eventID: id, instance: false)
        selections[key] = Selection(rule: operation.kind == .delete ? .off : scheduling.localReminder)
    }

    public mutating func applyNative(identity: OccurrenceIdentity, singleInstance: Bool, rule: EventReminder?, deleted: Bool) {
        let key = Key(identity, eventID: identity.providerEventID, instance: singleInstance)
        selections[key] = Selection(rule: deleted ? .off : rule)
    }

    public func reminder(for records: [CalendarOccurrence]) -> EventReminder? {
        for record in records {
            let identity = record.identity
            if record.isRecurring, let selection = selections[Key(identity, eventID: identity.providerEventID, instance: true)] {
                return selection.rule
            }
            if let selection = selections[Key(identity, eventID: identity.providerEventID, instance: false)] {
                return selection.rule
            }
            if let series = record.seriesID, let selection = selections[Key(identity, eventID: series, instance: false)] {
                return selection.rule
            }
        }
        return nil
    }
}
