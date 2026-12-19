import Foundation
import EventKit
import CryptoKit
import MorrowCore

actor AppleCalendarActions {
    private let store = EKEventStore()

    func calendars() throws -> [SourceCalendar] {
        try requireAccess()
        store.refreshSourcesIfNecessary()
        return store.calendars(for: .event).filter(\.allowsContentModifications).map { calendar in
            SourceCalendar(id: calendar.calendarIdentifier, sourceID: "eventkit/" + calendar.source.sourceIdentifier,
                           accountID: calendar.source.sourceIdentifier, name: calendar.title,
                           sourceName: calendar.source.title, allowsModifications: true)
        }.sorted { ($0.sourceName, $0.name, $0.id) < ($1.sourceName, $1.name, $1.id) }
    }

    func load(identity: OccurrenceIdentity) throws -> AppleEventDetails {
        try requireAccess()
        store.refreshSourcesIfNecessary()
        return try details(find(identity))
    }

    func load(details previous: AppleEventDetails) throws -> AppleEventDetails {
        try requireAccess()
        store.refreshSourcesIfNecessary()
        let event = try find(previous.providerIdentity, nativeIdentifier: previous.nativeEventIdentifier)
        return try details(event, originalIdentity: previous.occurrence.identity)
    }

    func save(draft: SchedulingDraft, editing: AppleEventDetails? = nil,
              scope: SchedulingEditScope = .occurrence) throws -> AppleEventDetails {
        try requireAccess()
        let draft = try draft.validated()
        if let recurrence = draft.recurrence, let start = draft.span.start {
            _ = try recurrence.occurrences(start: start, timeZoneID: draft.timeZoneID, limit: 1)
        }
        guard case .eventKit(let calendarID) = draft.destination,
              let calendar = store.calendar(withIdentifier: calendarID) else { throw SchedulingError.notFound }
        guard calendar.allowsContentModifications else { throw SchedulingError.readOnly }
        guard scope == .occurrence else { throw SchedulingError.unsupported }
        store.refreshSourcesIfNecessary()
        let event: EKEvent
        if let editing {
            event = try current(editing)
            guard editing.supportedScopes.contains(scope), canEdit(event) else { throw SchedulingError.readOnly }
            if editing.occurrence.isRecurring {
                guard draft.recurrence == editing.draft.recurrence,
                      calendarID == editing.occurrence.identity.calendarID else { throw SchedulingError.unsupported }
            }
        } else { event = EKEvent(eventStore: store) }
        event.calendar = calendar
        event.title = draft.title
        try Self.applySpan(draft.span, to: event)
        event.location = draft.location
        event.notes = draft.notes
        if case .existing(let link) = draft.conference, editing == nil || editing?.draft.conference != draft.conference {
            event.url = link.url
        } else if draft.conference == .none, let url = event.url,
                  (try? MeetingURL(url.absoluteString))?.isGoogleMeet == true {
            event.url = nil
        }
        if editing?.occurrence.isRecurring != true {
            event.recurrenceRules = try draft.recurrence.map { [try AppleRecurrence.native($0, timeZone: TimeZone(identifier: draft.timeZoneID) ?? .current)] }
        }
        try store.save(event, span: .thisEvent, commit: true)
        let original = editing.flatMap { previous in
            previous.occurrence.isRecurring || previous.providerIdentity != previous.occurrence.identity ? previous.occurrence.identity : nil
        }
        return try details(event, originalIdentity: original)
    }

    func delete(details: AppleEventDetails, scope: SchedulingEditScope) throws {
        try requireAccess()
        guard scope == .occurrence, details.supportedScopes.contains(scope) else { throw SchedulingError.unsupported }
        store.refreshSourcesIfNecessary()
        let event = try current(details)
        guard canEdit(event) else { throw SchedulingError.readOnly }
        try store.remove(event, span: .thisEvent, commit: true)
    }

    func conflicts(window: LoadedWindow, selected: Set<String>) throws -> [CalendarOccurrence] {
        try requireAccess()
        guard window.end > window.start, window.end.timeIntervalSince(window.start) <= 93 * 86400 else { throw SchedulingError.invalidDraft }
        store.refreshSourcesIfNecessary()
        let requested = selected.filter { $0.hasPrefix("eventkit/") }
        let calendars = store.calendars(for: .event).filter {
            requested.contains("eventkit/" + $0.source.sourceIdentifier + ":" + $0.calendarIdentifier)
        }
        guard calendars.count == requested.count else { throw SchedulingError.notFound }
        guard !calendars.isEmpty else { return [] }
        let predicate = store.predicateForEvents(withStart: window.start, end: window.end, calendars: calendars)
        let occurrences = try store.events(matching: predicate).filter { $0.status != .canceled && $0.availability != .free }.map { try details($0).occurrence }
        try requireAccess()
        return occurrences.sorted { $0.id < $1.id }
    }

    private func requireAccess() throws {
        guard EKEventStore.authorizationStatus(for: .event) == .fullAccess else { throw SchedulingError.permission }
    }

    nonisolated static func applySpan(_ span: EventSpan, to event: EKEvent) throws {
        let start: Date
        let end: Date
        let zone: TimeZone
        switch span {
        case .timed(let first, let last, let timeZoneID):
            guard let timeZone = TimeZone(identifier: timeZoneID) else { throw SchedulingError.invalidTime }
            start = first; end = last; zone = timeZone
        case .allDay(let first, let exclusiveEnd, _):
            zone = .current
            guard let firstDate = first.date(in: zone), let endDate = exclusiveEnd.date(in: zone) else { throw SchedulingError.invalidTime }
            start = firstDate; end = endDate.addingTimeInterval(-1)
        }
        event.isAllDay = false
        event.timeZone = zone
        event.isAllDay = span.isAllDay
        event.startDate = start
        event.endDate = end
    }

    nonisolated static func eventSpan(_ event: EKEvent) throws -> EventSpan {
        guard let start = event.startDate, let end = event.endDate else { throw SchedulingError.invalidDraft }
        let zone = event.timeZone ?? .current
        if event.isAllDay {
            guard let value = EventKitAllDaySpan.make(start: start, inclusiveEnd: end, timeZoneID: zone.identifier) else { throw SchedulingError.invalidDraft }
            return value
        }
        return .timed(start: start, end: end, timeZoneID: zone.identifier)
    }

    private func canEdit(_ event: EKEvent) -> Bool {
        event.calendar?.allowsContentModifications == true && event.status != .canceled &&
        (event.organizer?.isCurrentUser == true || (event.organizer == nil && (event.attendees?.isEmpty ?? true)))
    }

    private func find(_ identity: OccurrenceIdentity, nativeIdentifier: String? = nil) throws -> EKEvent {
        guard identity.sourceID == "eventkit/" + identity.accountID,
              let calendar = store.calendar(withIdentifier: identity.calendarID),
              calendar.source.sourceIdentifier == identity.accountID else { throw SchedulingError.notFound }
        let predicate = store.predicateForEvents(withStart: identity.originalStart.addingTimeInterval(-86400),
                                                end: identity.originalStart.addingTimeInterval(2 * 86400), calendars: [calendar])
        let candidates = store.events(matching: predicate).filter { matches($0, identity) }
        if candidates.count == 1, let event = candidates.first { return event }
        guard candidates.isEmpty else { throw SchedulingError.notFound }
        if let nativeIdentifier, let event = store.event(withIdentifier: nativeIdentifier),
           event.isDetached || !event.hasRecurrenceRules, matches(event, identity) { return event }
        if let event = store.calendarItem(withIdentifier: identity.providerEventID) as? EKEvent,
           event.isDetached || !event.hasRecurrenceRules, matches(event, identity) { return event }
        throw SchedulingError.notFound
    }

    private func matches(_ event: EKEvent, _ identity: OccurrenceIdentity) -> Bool {
        guard event.calendarItemIdentifier == identity.providerEventID,
              event.calendar?.calendarIdentifier == identity.calendarID,
              event.calendar?.source.sourceIdentifier == identity.accountID,
              let original = event.occurrenceDate ?? event.startDate else { return false }
        if let day = identity.originalDay {
            return event.isAllDay && LocalDay(containing: original, in: event.timeZone ?? .current) == day
        }
        return !event.isAllDay && abs(original.timeIntervalSince(identity.originalStart)) < 0.5
    }

    private func current(_ previous: AppleEventDetails) throws -> EKEvent {
        let event = try find(previous.providerIdentity, nativeIdentifier: previous.nativeEventIdentifier)
        guard try details(event).revision == previous.revision else { throw SchedulingError.changed }
        return event
    }

    private func details(_ event: EKEvent, originalIdentity: OccurrenceIdentity? = nil) throws -> AppleEventDetails {
        guard let calendar = event.calendar, let start = event.startDate,
              let nativeIdentifier = event.eventIdentifier else { throw SchedulingError.notFound }
        let zone = event.timeZone ?? .current
        let original = event.occurrenceDate ?? start
        let identity = OccurrenceIdentity(sourceID: "eventkit/" + calendar.source.sourceIdentifier,
            accountID: calendar.source.sourceIdentifier, calendarID: calendar.calendarIdentifier,
            providerEventID: originalIdentity?.providerEventID ?? event.calendarItemIdentifier, originalStart: originalIdentity?.originalStart ?? original,
            originalDay: event.isAllDay ? (originalIdentity?.originalDay ?? LocalDay(containing: original, in: zone)) : nil)
        let span = try Self.eventSpan(event)
        guard span.valid else { throw SchedulingError.invalidDraft }
        let text = [event.url?.absoluteString, event.location, event.notes].compactMap { $0 }.joined(separator: "\n")
        let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue)
        let links = (detector?.matches(in: text, range: NSRange(text.startIndex..., in: text)) ?? []).compactMap { match in
            match.url.flatMap { try? MeetingURL($0.absoluteString) }
        }
        let recurrence = AppleRecurrence.value(event.recurrenceRules, timeZone: zone, anchor: start)
        let writable = canEdit(event)
        let occurrence = CalendarOccurrence(identity: identity, title: event.title ?? "Untitled event", span: span,
            location: event.location ?? "", notes: event.notes ?? "", links: Array(Set(links)), canEdit: writable,
            isRecurring: event.hasRecurrenceRules || event.isDetached, isCancelled: event.status == .canceled,
            externalUID: event.calendarItemExternalIdentifier, isBusy: event.availability != .free)
        let draft = SchedulingDraft(destination: .eventKit(calendarID: calendar.calendarIdentifier), title: occurrence.title,
            span: span, location: occurrence.location, notes: occurrence.notes,
            conference: links.first(where: \.isGoogleMeet).map { .existing($0) } ?? .none, recurrence: recurrence)
        let encoder = JSONEncoder(); encoder.outputFormatting = .sortedKeys
        let payload = try encoder.encode(draft)
        let metadata = [nativeIdentifier, calendar.calendarIdentifier,
                        String(describing: event.lastModifiedDate), event.url?.absoluteString ?? "",
                        String(event.availability.rawValue), String(event.status.rawValue), String(writable),
                        event.organizer?.url.absoluteString ?? "",
                        (event.attendees ?? []).map { $0.url.absoluteString }.sorted().joined(separator: ",")]
                        + AppleRecurrence.fingerprint(event.recurrenceRules)
        let revision = SHA256.hash(data: payload + Data(metadata.joined(separator: "\n").utf8)).map { String(format: "%02x", $0) }.joined()
        return AppleEventDetails(occurrence: occurrence, draft: draft, revision: revision,
            supportedScopes: writable ? [.occurrence] : [], nativeEventIdentifier: nativeIdentifier,
            recurrenceEditable: !occurrence.isRecurring, existingGuestCount: event.attendees?.count ?? 0,
            nativeCalendarItemIdentifier: event.calendarItemIdentifier)
    }
}
