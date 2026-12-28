import Foundation
import MorrowCore

extension SchedulingWorkspace {
    var destinationID: String {
        get { form.destinationID }
        set { form.destinationID = newValue }
    }
    var title: String {
        get { form.title }
        set { form.title = newValue }
    }
    var date: Date {
        get { form.date }
        set { form.moveStart(to: newValue) }
    }
    var allDay: Bool {
        get { form.allDay }
        set { form.setAllDay(newValue) }
    }
    var endDay: Date {
        get { form.endDay }
        set {
            form.endDay = newValue
            form.endWasEdited = true
            form.chosenEnd = nil
        }
    }
    var clock: String {
        get { form.clock }
        set {
            form.clock = newValue
            form.chosenStart = nil
            if form.endWasEdited != true { form.suggestEnd() }
        }
    }
    var endClock: String {
        get { form.endClock ?? "" }
        set {
            form.endClock = newValue
            form.endWasEdited = true
            form.chosenEnd = nil
        }
    }
    var range: SchedulingRange { form.range }
    var chosenEnd: Date? { form.chosenEnd }
    var reminderClock: String {
        get { form.reminderClock ?? "09:00" }
        set { form.reminderClock = newValue }
    }
    var reminderDaysBefore: Int? {
        get { form.reminderDaysBefore }
        set { form.reminderDaysBefore = newValue }
    }
    var timedReminder: EventReminder? {
        get { form.timedReminder }
        set { form.timedReminder = newValue }
    }
    var timeZoneID: String {
        get { form.timeZoneID }
        set { form.timeZoneID = newValue }
    }
    var location: String {
        get { form.location }
        set { form.location = newValue }
    }
    var notes: String {
        get { form.notes }
        set { form.notes = newValue }
    }
    var guestText: String {
        get { form.guestText }
        set { form.guestText = newValue }
    }
    var invitationsConfirmed: Bool {
        get { form.invitationsConfirmed }
        set { form.invitationsConfirmed = newValue }
    }
    var includeMeet: Bool {
        get { form.includeMeet }
        set { form.includeMeet = newValue }
    }
    var existingLink: String {
        get { form.existingLink }
        set { form.existingLink = newValue }
    }
    var repeatFrequency: String {
        get { form.repeatFrequency }
        set { form.repeatFrequency = newValue }
    }
    var repeatInterval: Int {
        get { form.repeatInterval }
        set { form.repeatInterval = newValue }
    }
    var repeatCount: Int {
        get { form.repeatCount }
        set { form.repeatCount = newValue }
    }
    var repeatUntil: Date {
        get { form.repeatUntil }
        set { form.repeatUntil = newValue }
    }
    var repeatByDate: Bool {
        get { form.repeatByDate }
        set { form.repeatByDate = newValue }
    }
    var repeatWeekdays: Set<Int> {
        get { form.repeatWeekdays }
        set { form.repeatWeekdays = newValue }
    }
    var comparisonZoneIDs: [String] {
        get {
            var seen: Set<String> = [timeZoneID]
            return form.compareZones.split(separator: ",")
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty && seen.insert($0).inserted && TimeZone(identifier: $0) != nil }
        }
        set { form.compareZones = newValue.joined(separator: ", ") }
    }
    var quickText: String {
        get { form.quickText }
        set { form.quickText = newValue }
    }
    var chosenStart: Date? { form.chosenStart }
}
