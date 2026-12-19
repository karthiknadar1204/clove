import Foundation
import MorrowCore

struct AppleEventDetails: Codable, Equatable, Sendable {
    var occurrence: CalendarOccurrence
    var draft: SchedulingDraft
    var revision: String
    var supportedScopes: [SchedulingEditScope]
    var nativeEventIdentifier: String
    var recurrenceEditable: Bool
    var existingGuestCount: Int
    var nativeCalendarItemIdentifier: String? = nil

    var providerIdentity: OccurrenceIdentity {
        let logical = occurrence.identity
        return OccurrenceIdentity(sourceID: logical.sourceID, accountID: logical.accountID, calendarID: logical.calendarID,
                                  providerEventID: nativeCalendarItemIdentifier ?? logical.providerEventID,
                                  originalStart: logical.originalStart, originalDay: logical.originalDay)
    }
}
