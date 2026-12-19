import Foundation

/// A locally retained draft for the deliberately small owned-calendar writer.
public struct GoogleEventDraft: Codable, Equatable, Sendable {
    public var connectionID: String
    public var calendarID: String
    public var title: String
    public var start: Date
    public var end: Date
    public var timeZoneID: String
    public var guests: [String]
    public var invitationsConfirmed: Bool
    public var editingOperationID: String?
    public var scheduling: GoogleScheduleFields?
    public init(connectionID: String, calendarID: String, title: String = "", start: Date = .now, end: Date = Date().addingTimeInterval(1800), timeZoneID: String = TimeZone.current.identifier, guests: [String] = [], invitationsConfirmed: Bool = false, editingOperationID: String? = nil, scheduling: GoogleScheduleFields? = nil) {
        self.connectionID = connectionID; self.calendarID = calendarID; self.title = title; self.start = start; self.end = end; self.timeZoneID = timeZoneID; self.guests = guests; self.invitationsConfirmed = invitationsConfirmed; self.editingOperationID = editingOperationID; self.scheduling = scheduling
    }
    public static func cancellation(of event: SchedulingDraft, scope: SchedulingEditScope, notifyGuests: Bool) throws -> Self {
        guard case .google(let connectionID, let calendarID) = event.destination,
              !connectionID.isEmpty, !calendarID.isEmpty, event.span.valid,
              let start = event.span.start, let end = event.span.end else { throw ProviderError.invalidEvent }
        let title = event.title.trimmingCharacters(in: .whitespacesAndNewlines)
        return Self(connectionID: connectionID, calendarID: calendarID, title: title.isEmpty ? "Untitled event" : title,
                    start: start, end: end, timeZoneID: event.timeZoneID, invitationsConfirmed: notifyGuests,
                    scheduling: GoogleScheduleFields(span: event.span, conference: .none, scope: scope))
    }

    public func validated() throws -> Self {
        guard !connectionID.isEmpty, !calendarID.isEmpty, !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              title.count <= 500, start.timeIntervalSince1970.isFinite, end.timeIntervalSince1970.isFinite, end > start,
              SchedulingRange.isWithinDurationLimit(scheduling?.span ?? .timed(start: start, end: end, timeZoneID: timeZoneID),
                                                    timedDays: scheduling == nil ? 7 : 31),
              TimeZone(identifier: timeZoneID) != nil, guests.count <= 20,
              guests.isEmpty || invitationsConfirmed,
              guests.allSatisfy({ $0.count <= 254 && $0.range(of: #"^[A-Za-z0-9.!#$%&'*+/=?^_`{|}~-]+@[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+$"#, options: .regularExpression) != nil }) else { throw ProviderError.invalidEvent }
        var copy = self
        if let scheduling {
            guard scheduling.span.valid, scheduling.span.start == start, scheduling.span.end == end,
                  scheduling.location.count <= 2000, scheduling.notes.count <= 20000,
                  scheduling.recurrenceRules.count <= 1,
                  scheduling.recurrenceRules.isEmpty || RecurrenceRule.parseGoogle(scheduling.recurrenceRules, timeZoneID: timeZoneID) != nil else { throw ProviderError.invalidEvent }
            if case .existing(let link) = scheduling.conference, !link.isGoogleMeet { throw ProviderError.unsupported }
        }
        copy.start = Date(timeIntervalSince1970: start.timeIntervalSince1970.rounded(.down))
        copy.end = Date(timeIntervalSince1970: end.timeIntervalSince1970.rounded(.down))
        if var rich = copy.scheduling, case .timed(_, _, let zone) = rich.span {
            rich.span = .timed(start: copy.start, end: copy.end, timeZoneID: zone); copy.scheduling = rich
        }
        guard copy.end > copy.start else { throw ProviderError.invalidEvent }
        copy.title = title.trimmingCharacters(in: .whitespacesAndNewlines); copy.guests = Array(Set(guests)).sorted(); return copy
    }
}
