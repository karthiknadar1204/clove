import Foundation

public struct MeetingDraft: Equatable, Codable, Sendable {
    public var title = ""
    public var calendar = "Choose a calendar"
    public var date = Date()
    public var start = Date()
    public var end = Date().addingTimeInterval(1800)
    public var timeZone = "Asia/Kolkata"
    public var allDay = false
    public var video = "No video call"
    public var guests = ""
    public var location = ""
    public var notes = ""
    public var repeatRule = "Does not repeat"
    public var recurrenceScope = "This meeting only"
    public var recurrenceEnd = Date()
    public var quickAdd = ""

    public init() {}
}
