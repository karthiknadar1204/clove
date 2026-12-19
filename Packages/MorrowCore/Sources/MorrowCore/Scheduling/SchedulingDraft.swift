import Foundation

public enum SchedulingDestination: Codable, Equatable, Sendable {
    case google(connectionID: String, calendarID: String)
    case eventKit(calendarID: String)
}

public enum SchedulingConference: Codable, Equatable, Sendable {
    case googleMeet
    case none
    case existing(MeetingURL)
}

public enum SchedulingEditScope: String, Codable, CaseIterable, Sendable {
    case occurrence, series
    public var label: String { self == .occurrence ? "This occurrence only" : "Entire series" }
}

public struct SchedulingDraft: Codable, Equatable, Sendable {
    public var destination: SchedulingDestination
    public var title: String
    public var span: EventSpan
    public var location: String
    public var notes: String
    public var guests: [String]
    public var invitationsConfirmed: Bool
    public var conference: SchedulingConference
    public var recurrence: RecurrenceRule?
    public var localReminder: EventReminder?
    public init(destination: SchedulingDestination, title: String = "", span: EventSpan,
                location: String = "", notes: String = "", guests: [String] = [],
                invitationsConfirmed: Bool = false, conference: SchedulingConference = .googleMeet,
                recurrence: RecurrenceRule? = nil) {
        self.destination = destination; self.title = title; self.span = span
        self.location = location; self.notes = notes; self.guests = guests
        self.invitationsConfirmed = invitationsConfirmed; self.conference = conference; self.recurrence = recurrence
    }
    public var timeZoneID: String {
        switch span { case .timed(_, _, let zone), .allDay(_, _, let zone): zone }
    }
    public func validated() throws -> Self {
        guard span.valid, let first = span.start, let last = span.end, last > first,
              SchedulingRange.isWithinDurationLimit(span, timedDays: 31), !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              title.count <= 500, location.count <= 2000, notes.count <= 20000, guests.count <= 20,
              guests.isEmpty || invitationsConfirmed,
              guests.allSatisfy({ $0.count <= 254 && $0.range(of: #"^[A-Za-z0-9.!#$%&'*+/=?^_`{|}~-]+@[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+$"#, options: .regularExpression) != nil }) else { throw SchedulingError.invalidDraft }
        if case .eventKit = destination {
            guard guests.isEmpty, conference != .googleMeet else { throw SchedulingError.unsupported }
        }
        if case .existing(let link) = conference, !link.isGoogleMeet { throw SchedulingError.unsupported }
        if let recurrence { _ = try recurrence.validated() }
        var copy = self; copy.title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        copy.guests = Array(Set(guests.map { $0.lowercased() })).sorted()
        return copy
    }
}

public enum SchedulingError: String, Error, Sendable {
    case invalidDraft, invalidRecurrence, invalidTime, unsupported, readOnly, changed, permission, notFound, storage
    public var message: String {
        switch self {
        case .invalidDraft: "Check the title, dates, calendar, and reviewed guest addresses. Your draft is kept."
        case .invalidRecurrence: "Choose a supported repeat rule with a valid end condition."
        case .invalidTime: "This local time does not exist or needs a daylight-saving choice."
        case .unsupported: "This source does not support that change here. Open its calendar app for advanced changes."
        case .readOnly: "This is an invitation or read-only event. Only the organizer can make this change."
        case .changed: "The event changed elsewhere. Reload its current values before editing again."
        case .permission: "Calendar or Reminders access is unavailable. Other connected sources are kept."
        case .notFound: "The event is no longer available. Refresh your calendar."
        case .storage: "The operation could not be saved locally. Your provider was not retried."
        }
    }
}
