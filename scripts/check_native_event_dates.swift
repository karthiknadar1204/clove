import EventKit
import Foundation
import MorrowCore

@main
struct NativeEventDatesCheck {
    static func main() throws {
        let store = EKEventStore()
        var checks = 0
        for day in [try LocalDay(year: 2027, month: 3, day: 13), try LocalDay(year: 2027, month: 11, day: 6)] {
            for count in [1, 2, 7] {
                let last = day.adding(days: count)!
                let requested = EventSpan.allDay(start: day, exclusiveEnd: last, timeZoneID: "America/New_York")
                let floating = EventSpan.allDay(start: day, exclusiveEnd: last, timeZoneID: TimeZone.current.identifier)
                let event = EKEvent(eventStore: store)
                try AppleCalendarActions.applySpan(requested, to: event)
                precondition(event.isAllDay, "Assigning dates/time zone changed all-day into timed")
                let created = try AppleCalendarActions.eventSpan(event)
                precondition(created == floating, "All-day dates did not round-trip")
                checks += 1
                try AppleCalendarActions.applySpan(floating, to: event)
                let edited = try AppleCalendarActions.eventSpan(event)
                precondition(edited == floating, "Re-editing extended the all-day range")
                checks += 1
                let timed = EventSpan.timed(start: Date(timeIntervalSince1970: 1_805_000_000), end: Date(timeIntervalSince1970: 1_805_001_800), timeZoneID: "America/New_York")
                try AppleCalendarActions.applySpan(timed, to: event)
                let converted = try AppleCalendarActions.eventSpan(event)
                precondition(!event.isAllDay && converted == timed, "All-day to timed conversion changed its instants")
                checks += 1
            }
        }
        let originalStart = Date(timeIntervalSince1970: 1_805_000_000)
        let logical = OccurrenceIdentity(sourceID: "eventkit/test-source", accountID: "test-source", calendarID: "test-calendar",
                                         providerEventID: "original-series-id", originalStart: originalStart)
        let timed = EventSpan.timed(start: originalStart, end: originalStart.addingTimeInterval(1800), timeZoneID: "UTC")
        let occurrence = CalendarOccurrence(identity: logical, title: "Synthetic detached occurrence", span: timed, canEdit: true, isRecurring: true)
        let draft = SchedulingDraft(destination: .eventKit(calendarID: logical.calendarID), title: occurrence.title, span: timed, conference: .none)
        let aliased = AppleEventDetails(occurrence: occurrence, draft: draft, revision: "synthetic", supportedScopes: [.occurrence],
                                       nativeEventIdentifier: "physical-event-id", recurrenceEditable: false, existingGuestCount: 0,
                                       nativeCalendarItemIdentifier: "detached-item-id")
        precondition(aliased.occurrence.identity == logical && aliased.providerIdentity.providerEventID == "detached-item-id",
                     "Logical and physical occurrence identities must remain separate")
        checks += 1
        let data = try JSONEncoder().encode(aliased)
        let restored = try JSONDecoder().decode(AppleEventDetails.self, from: data)
        precondition(restored == aliased && restored.providerIdentity.originalStart == logical.originalStart,
                     "Restart lost the physical alias or original occurrence start")
        checks += 1
        var oldRecord = try JSONSerialization.jsonObject(with: data) as! [String: Any]
        oldRecord.removeValue(forKey: "nativeCalendarItemIdentifier")
        let oldData = try JSONSerialization.data(withJSONObject: oldRecord)
        let legacy = try JSONDecoder().decode(AppleEventDetails.self, from: oldData)
        precondition(legacy.nativeCalendarItemIdentifier == nil && legacy.providerIdentity == logical,
                     "A pre-alias record must still decode using its original provider identity")
        checks += 1
        print("PASS \(checks) native EventKit date and identity round-trips; no calendar reads or writes")
    }
}
