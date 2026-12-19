import Foundation

/// Selected Google event fields. Unused attendee and customer payloads are discarded.
public struct GoogleEventRecord: Codable, Equatable, Sendable {
    public struct When: Codable, Equatable, Sendable {
        public var date: String?
        public var dateTime: String?
        public var timeZone: String?
        public init(date: String? = nil, dateTime: String? = nil, timeZone: String? = nil) { self.date = date; self.dateTime = dateTime; self.timeZone = timeZone }
        public func day() -> LocalDay? {
            guard let date else { return nil }
            let parts = date.split(separator: "-").compactMap { Int($0) }
            guard parts.count == 3 else { return nil }
            return try? LocalDay(year: parts[0], month: parts[1], day: parts[2])
        }
        public func instant() -> Date? {
            guard let dateTime else { return nil }
            let parser = ISO8601DateFormatter(); parser.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            return parser.date(from: dateTime) ?? ISO8601DateFormatter().date(from: dateTime)
        }
    }
    public struct Conference: Codable, Equatable, Sendable {
        public struct Entry: Codable, Equatable, Sendable { public var entryPointType: String?; public var uri: String? }
        public struct Request: Codable, Equatable, Sendable {
            public struct Status: Codable, Equatable, Sendable { public var statusCode: String? }
            public var status: Status?
        }
        public var entryPoints: [Entry]?
        public var createRequest: Request?
    }
    public var id: String
    public var iCalUID: String?
    public var etag: String?
    public var summary: String?
    public var status: String?
    public var start: When?
    public var end: When?
    public var originalStartTime: When?
    public var recurringEventId: String?
    public var recurrence: [String]?
    public var location: String?
    public var description: String?
    public var hangoutLink: String?
    public var conferenceData: Conference?
    public struct Properties: Codable, Equatable, Sendable { public var `private`: [String: String]? }
    public var extendedProperties: Properties?
    public var operationID: String? { extendedProperties?.private?["morrowOperation"] }
    public var htmlLink: String?
    public struct Person: Codable, Equatable, Sendable {
        public var email: String?
        public var isSelf: Bool?
        enum CodingKeys: String, CodingKey { case email; case isSelf = "self" }
    }
    public var organizer: Person?
    public var attendees: [Person]?
    public var transparency: String?

    public func editableRecurrence(calendarZone: String) throws -> RecurrenceRule? {
        guard let recurrence, !recurrence.isEmpty else { return nil }
        guard let rule = RecurrenceRule.parseGoogle(recurrence, timeZoneID: start?.timeZone ?? calendarZone) else {
            throw ProviderError.unsupported
        }
        return rule
    }

    func validateSchedulingEdit(_ fields: GoogleScheduleFields, calendarZone: String) throws {
        guard canEditConference else { throw ProviderError.unsupported }
        if recurringEventId != nil {
            guard fields.scope == .occurrence, fields.recurrenceRules.isEmpty else { throw ProviderError.unsupported }
        } else if try editableRecurrence(calendarZone: calendarZone) != nil {
            guard fields.scope == .series else { throw ProviderError.unsupported }
        }
    }

    public var canEditConference: Bool {
        (conferenceData == nil && hangoutLink == nil) || meetLink != nil
    }

    public var meetLink: MeetingURL? {
        ([hangoutLink].compactMap { $0 } + (conferenceData?.entryPoints ?? []).filter { $0.entryPointType == "video" }.compactMap(\.uri))
            .compactMap { try? MeetingURL($0) }.first(where: \.isGoogleMeet)
    }
    public var conferenceState: String { meetLink != nil ? "ready" : conferenceData?.createRequest?.status?.statusCode ?? "pending" }
    public func eventSpan(fallbackTimeZoneID: String) -> EventSpan? {
        guard let start, let end else { return nil }
        let zone = start.timeZone ?? fallbackTimeZoneID
        if let first = start.day(), let last = end.day() { return .allDay(start: first, exclusiveEnd: last, timeZoneID: zone) }
        if let first = start.instant(), let last = end.instant() { return .timed(start: first, end: last, timeZoneID: zone) }
        return nil
    }
    public var existingMeetLinks: [MeetingURL] {
        let text = [location, description].compactMap { $0 }.joined(separator: "\n")
        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) else { return [] }
        return detector.matches(in: text, range: NSRange(text.startIndex..., in: text)).compactMap { match in
            guard let url = match.url, let link = try? MeetingURL(url.absoluteString), link.isGoogleMeet else { return nil }; return link
        }
    }
    public func matches(_ draft: GoogleEventDraft) -> Bool {
        guard summary == draft.title else { return false }
        if let rich = draft.scheduling {
            switch rich.span {
            case .timed(let first, let last, _): guard start?.instant() == first, end?.instant() == last else { return false }
            case .allDay(let first, let last, _): guard start?.day() == first, end?.day() == last else { return false }
            }
            guard (location ?? "") == rich.location else { return false }
            var expectedNotes = rich.notes
            if case .existing(let link) = rich.conference, !expectedNotes.contains(link.value) { expectedNotes += (expectedNotes.isEmpty ? "" : "\n") + link.value }
            guard (description ?? "") == expectedNotes else { return false }
            switch rich.conference {
            case .googleMeet:
                let requestState = conferenceData?.createRequest?.status?.statusCode
                guard meetLink != nil || ["pending", "success", "failure"].contains(requestState ?? "") else { return false }
            case .none, .existing:
                guard meetLink == nil, conferenceData == nil else { return false }
            }
            if recurringEventId == nil {
                if rich.recurrenceRules.isEmpty { guard (recurrence ?? []).isEmpty else { return false } }
                else { guard let actual = RecurrenceRule.parseGoogle(recurrence ?? [], timeZoneID: draft.timeZoneID), actual == RecurrenceRule.parseGoogle(rich.recurrenceRules, timeZoneID: draft.timeZoneID) else { return false } }
            }
            if rich.replaceGuests, Set((attendees ?? []).compactMap(\.email).map { $0.lowercased() }) != Set(draft.guests.map { $0.lowercased() }) { return false }
            return true
        }
        return start?.instant() == draft.start && end?.instant() == draft.end
    }
    public func occurrence(connection: ProviderConnection, calendar: ProviderCalendar) -> CalendarOccurrence? {
        guard status != "cancelled", !id.isEmpty, let start, let end else { return nil }
        let zone = start.timeZone ?? calendar.timeZoneID ?? TimeZone.current.identifier
        guard TimeZone(identifier: zone) != nil else { return nil }
        let span: EventSpan
        if let first = start.day(), let last = end.day() { span = .allDay(start: first, exclusiveEnd: last, timeZoneID: zone) }
        else if let first = start.instant(), let last = end.instant() { span = .timed(start: first, end: last, timeZoneID: zone) }
        else { return nil }
        guard span.valid else { return nil }
        let original = originalStartTime?.instant() ?? originalStartTime?.day()?.date(in: TimeZone(identifier: zone)!) ?? span.start!
        let source = GoogleCalendarIdentity.sourceID(connectionID: connection.id, calendarID: calendar.id)
        let identity = OccurrenceIdentity(sourceID: source, accountID: connection.subject, calendarID: calendar.id, providerEventID: id, originalStart: original, originalDay: span.isAllDay ? (originalStartTime?.day() ?? start.day()) : nil)
        var occurrence = CalendarOccurrence(identity: identity, title: summary ?? "Untitled event", span: span, location: location ?? "", notes: description ?? "", links: Array(Set((meetLink.map { [$0] } ?? []) + existingMeetLinks)), canEdit: calendar.accessRole == "owner" && connection.scopes.contains(GoogleScopes.ownedEvents) && organizer?.isSelf == true, isRecurring: recurringEventId != nil || recurrence?.isEmpty == false, reliableIdentity: iCalUID.flatMap { $0.isEmpty ? nil : $0 }.map { ProviderOccurrenceIdentity(provider: "google", account: connection.subject, calendar: calendar.id, event: $0, originalStart: original) }, externalUID: iCalUID, isBusy: transparency != "transparent")
        occurrence.seriesID = recurringEventId
        return occurrence
    }
}
