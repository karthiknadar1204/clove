import Foundation
import MorrowCore

struct SchedulingChoice: Identifiable, Equatable {
    let id: String
    let name: String
    let destination: SchedulingDestination
    let permitsGuests: Bool
    let permitsMeet: Bool
}

struct SchedulingReceipt: Codable, Equatable {
    var title: String
    var span: EventSpan
    var calendarName: String
    var link: MeetingURL?
    var conferenceStatus: String
    var invitationStatus: String
    var scope: String
    var isCanceled: Bool
    var eventID: String
    var recurrenceSummary: String
    var localReminder: EventReminder?
}

struct SchedulingForm: Codable, Equatable {
    var destinationID = ""
    var title = ""
    var date = Date().addingTimeInterval(3600)
    var allDay = false
    var endDay = Date().addingTimeInterval(3600)
    var clock = "09:00"
    var durationMinutes = 30
    var endClock: String?
    var endWasEdited: Bool?
    var chosenEnd: Date?
    var timedZoneID: String?
    var timedReminder: EventReminder?
    var reminderDaysBefore: Int? = 0
    var reminderClock: String?
    var timeZoneID = TimeZone.current.identifier
    var location = ""
    var notes = ""
    var guestText = ""
    var invitationsConfirmed = false
    var includeMeet = true
    var existingLink = ""
    var repeatFrequency = "none"
    var repeatInterval = 1
    var repeatCount = 8
    var repeatUntil = Date().addingTimeInterval(86400 * 30)
    var repeatByDate = false
    var repeatWeekdays = Set<Int>()
    var compareZones = "America/New_York, Europe/London"
    var quickText = ""
    var chosenStart: Date?
}

struct SchedulingStoredState: Codable {
    var form: SchedulingForm
    var googleTarget: GoogleEventRecord?
    var appleTarget: AppleEventDetails?
    var editScope: SchedulingEditScope
    var operationID: String?
    var applePendingOperationID: String?
    var originalIdentity: OccurrenceIdentity?
    var googleInstance: GoogleEventRecord?
    var receipt: SchedulingReceipt?
    var hasSavedDraft: Bool?
}

struct AppleSchedulingIntent: Codable {
    enum State: String, Codable { case sending, unknown, succeeded, rejected, acknowledged }
    var id: String
    var kind: String
    var state: State
    var draft: SchedulingDraft
    var original: AppleEventDetails?
    var result: AppleEventDetails?
    var createdAt: Date
}
