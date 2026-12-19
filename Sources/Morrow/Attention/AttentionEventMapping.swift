import Foundation
import MorrowCore

enum AttentionEventMapping {
    static func aliases(_ event: CanonicalOccurrence) -> Set<String> {
        event.records.reduce(into: Set<String>()) { $0.formUnion(aliases($1)) }
    }
    static func aliases(_ record: CalendarOccurrence) -> Set<String> {
        var result = Set<String>()
            let raw = record.identity
            let parts = [raw.sourceID, raw.accountID, raw.calendarID, raw.providerEventID,
                         record.isRecurring ? raw.originalDay.map { "day/\($0.year)/\($0.month)/\($0.day)" } ?? "time/\(raw.originalStart.timeIntervalSinceReferenceDate)" : "single"]
            result.insert("raw/" + key(parts))
            if let value = record.reliableIdentity {
                result.insert("provider/" + key([value.provider, value.account, value.calendar, value.event,
                    record.isRecurring ? "time/\(value.originalStart.timeIntervalSinceReferenceDate)" : "single"]))
            }
        return result
    }

    static func aliases(_ result: AppleEventDetails) -> Set<String> {
        let original = result.occurrence
        let physical = CalendarOccurrence(identity: result.providerIdentity, title: original.title, span: original.span, isRecurring: original.isRecurring)
        return aliases(original).union(aliases(physical))
    }

    @MainActor
    static func events(local: LocalWorkspace, providers: ProviderWorkspace?, now: Date, after wake: Date?,
                       reminderFor: (CanonicalOccurrence) -> EventReminder?) -> [AttentionEvent] {
        let state = local.readableState
        let snapshots = Dictionary(uniqueKeysWithValues: state.snapshots.map { ($0.sourceID, $0) })
        return state.visible.compactMap { event in
            let span = event.primary.span
            guard let start = span.start, let end = span.end,
                  end > now, start < now.addingTimeInterval(14 * 86400) else { return nil }
            let reminder = reminderFor(event)
            let allDayZone: TimeZone?
            if case .allDay(_, _, let zone) = span {
                guard case .day = reminder, let timeZone = TimeZone(identifier: zone) else { return nil }
                allDayZone = timeZone
            } else {
                allDayZone = nil
            }
            let fresh = event.records.allSatisfy { record in
                guard let snapshot = snapshots[record.identity.sourceID], snapshot.failureCategory == nil,
                      !state.failures.contains(where: { $0.sourceID == snapshot.sourceID }),
                      now.timeIntervalSince(snapshot.lastSuccess) >= -60, now.timeIntervalSince(snapshot.lastSuccess) <= 300,
                      wake.map({ snapshot.lastSuccess >= $0 }) ?? true,
                      snapshot.windows.contains(where: { $0.start <= start && $0.end > start }),
                      record.span.start == start, record.span.end == end else { return false }
                if record.identity.sourceID.hasPrefix("google/") {
                    return providers?.connections.contains { $0.subject == record.identity.accountID && $0.health == .ready && GoogleScopes.permitsRead($0.scopes) } == true
                }
                return local.permission.canRead
            }
            let calendar = state.snapshots.flatMap(\.calendars).first { $0.sourceID == event.primary.identity.sourceID && $0.id == event.primary.identity.calendarID }
            var result = AttentionEvent(id: event.id, aliases: aliases(event), calendarKeys: Set(event.records.map { $0.identity.sourceID + ":" + $0.identity.calendarID }),
                                        title: event.primary.title, calendarLabel: calendar.map { $0.name + " · " + $0.sourceName } ?? "Calendar",
                                        start: start, end: end, fresh: fresh)
            result.reminder = reminder
            result.allDayTimeZone = allDayZone
            if !result.isAllDay {
                let preferred = local.projection.link(for: event)
                result.meetURL = preferred.flatMap { $0.isGoogleMeet ? $0 : nil } ?? local.projection.links(for: event).first(where: \.isGoogleMeet)
            }
            return result
        }
    }

    private static func key(_ parts: [String]) -> String { parts.map { Data($0.utf8).base64EncodedString() }.joined(separator: ".") }
}
