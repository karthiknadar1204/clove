import Foundation
import EventKit
import CoreGraphics

public actor EventKitCalendarSource: CalendarSource {
    private let store = EKEventStore()
    public init() {}

    public func authorization() -> CalendarPermission {
        switch EKEventStore.authorizationStatus(for: .event) {
        case .notDetermined: .notDetermined
        case .fullAccess: .fullAccess
        case .denied: .denied
        case .restricted: .restricted
        case .writeOnly: .writeOnly
        @unknown default: .denied
        }
    }

    public func requestAccess() async throws -> CalendarPermission {
        if try await store.requestFullAccessToEvents() {
            store.reset()
            try await EventKitAccess.waitForAuthorization(of: .event)
        }
        return authorization()
    }

    public func fetch(windows: [LoadedWindow], selectedCalendars: Set<String>?, now: Date) throws -> [SourceFetchResult] {
        guard authorization().canRead else { throw LocalDataError.calendarPermission }
        guard windows.count <= 2, windows.allSatisfy({ $0.end > $0.start && $0.end.timeIntervalSince($0.start) < 94 * 86400 }) else { throw LocalDataError.invalidDate }
        let calendars = store.calendars(for: .event)
        let grouped = Dictionary(grouping: calendars, by: { $0.source.sourceIdentifier })
        var result: [SourceFetchResult] = []
        for (accountID, sourceCalendars) in grouped.sorted(by: { $0.key < $1.key }) {
            try Task.checkCancellation()
            let sourceID = "eventkit/" + accountID
            let name = sourceCalendars.first?.source.title ?? "Apple Calendar"
            let descriptors = sourceCalendars.map {
                SourceCalendar(id: $0.calendarIdentifier, sourceID: sourceID, accountID: accountID,
                               name: $0.title, sourceName: name, colorHex: colorHex($0.cgColor), allowsModifications: $0.allowsContentModifications,
                               isSelected: selectedCalendars?.contains(sourceID + ":" + $0.calendarIdentifier) ?? true)
            }
            let selected = sourceCalendars.filter { selectedCalendars?.contains(sourceID + ":" + $0.calendarIdentifier) ?? true }
            var events: [String: CalendarOccurrence] = [:]
            if !selected.isEmpty {
                for window in windows {
                    let predicate = store.predicateForEvents(withStart: window.start, end: window.end, calendars: selected)
                    for event in store.events(matching: predicate) {
                        guard let value = occurrence(event, sourceID: sourceID, accountID: accountID) else { continue }
                        events[value.id] = value
                    }
                }
            }
            guard authorization().canRead else { throw LocalDataError.calendarPermission }
            result.append(.success(SourceSnapshot(sourceID: sourceID, sourceName: name, accountID: accountID,
                                                   calendars: descriptors, events: events.values.sorted(by: { $0.id < $1.id }),
                                                   windows: windows, lastSuccess: now)))
        }
        return result
    }

    private func colorHex(_ color: CGColor?) -> String {
        guard let rgb = color?.converted(to: CGColorSpaceCreateDeviceRGB(), intent: .defaultIntent, options: nil),
              let values = rgb.components, values.count >= 3 else { return "#6b57cf" }
        return String(format: "#%02x%02x%02x", Int(values[0] * 255), Int(values[1] * 255), Int(values[2] * 255))
    }

    private func occurrence(_ event: EKEvent, sourceID: String, accountID: String) -> CalendarOccurrence? {
        guard let start = event.startDate, let end = event.endDate, let calendar = event.calendar else { return nil }
        let zone = event.timeZone ?? .current
        let original = event.occurrenceDate ?? start
        let span: EventSpan
        if event.isAllDay {
            guard let value = EventKitAllDaySpan.make(start: start, inclusiveEnd: end, timeZoneID: zone.identifier) else { return nil }
            span = value
        } else { span = .timed(start: start, end: end, timeZoneID: zone.identifier) }
        guard span.valid else { return nil }
        let identity = OccurrenceIdentity(sourceID: sourceID, accountID: accountID, calendarID: calendar.calendarIdentifier,
                                          providerEventID: event.calendarItemIdentifier, originalStart: original,
                                          originalDay: event.isAllDay ? LocalDay(containing: original, in: zone) : nil)
        let linkText = [event.url?.absoluteString, event.location, event.notes].compactMap { $0 }.joined(separator: "\n")
        var links: [MeetingURL] = []
        if let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) {
            for match in detector.matches(in: linkText, range: NSRange(linkText.startIndex..., in: linkText)) {
                if let url = match.url, let valid = try? MeetingURL(url.absoluteString), !links.contains(valid) { links.append(valid) }
            }
        }
        let ownsEvent = event.organizer?.isCurrentUser == true || (event.organizer == nil && (event.attendees?.isEmpty ?? true))
        return CalendarOccurrence(identity: identity, title: event.title ?? "Untitled event", span: span,
                                  location: event.location ?? "", notes: event.notes ?? "", links: links,
                                  canEdit: calendar.allowsContentModifications && ownsEvent,
                                  isRecurring: event.hasRecurrenceRules || event.isDetached,
                                  isCancelled: event.status == .canceled, externalUID: event.calendarItemExternalIdentifier, isBusy: event.availability != .free)
    }
}
