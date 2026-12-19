#if DEBUG
import Foundation
import MorrowCore

enum DevelopmentFixtures {
    static let longTitleEvents: [AgendaItem] = [
        .init(id: "sample-long-event", time: "10:00", title: "Accessibility and international customer onboarding review with the extended design team", detail: "Google Meet · Work", provider: .google)
    ]
    static let longTitleRooms: [RoomItem] = [
        .init(id: "sample-long-room", title: "International customer onboarding and accessibility design team room", provider: .google, url: "meet.google.com/design-team", route: "Chrome · Work profile")
    ]
    static let events: [AgendaItem] = [
        .init(id: "sample-design", time: "10:00", title: "Design sync", detail: "Google Meet · Work", provider: .google),
        .init(id: "sample-portfolio", time: "11:30", title: "Portfolio review", detail: "Zoom · Studio · 45 min", provider: .zoom),
        .init(id: "sample-interview", time: "16:00", title: "Customer interview", detail: "Teams · Client · 30 min", provider: .teams),
        .init(id: "sample-parcel", time: "17:00", title: "Pick up parcel", detail: "Personal · No call link", provider: nil)
    ]
    static let rooms: [RoomItem] = [
        .init(id: "sample-design-room", title: "Design team room", provider: .google, url: "meet.google.com/design-team", route: "Chrome · Work profile"),
        .init(id: "sample-standup-room", title: "Studio standup", provider: .zoom, url: "zoom.us/j/12345678900", route: "Zoom app")
    ]
    static let nextDayEvents: [AgendaItem] = [
        .init(id: "sample-planning", time: "09:30", title: "Planning session", detail: "Google Meet · Work", provider: .google),
        .init(id: "sample-checkin", time: "14:00", title: "Client check-in", detail: "Teams · Client", provider: .teams)
    ]
    static var meetingDraft: MeetingDraft {
        var draft = MeetingDraft()
        draft.title = "Design review"
        draft.calendar = "Work · Sample account"
        draft.video = "Google Meet · Work account"
        draft.notes = "Review the new onboarding flow."
        draft.guests = "nora@studio.example, sam@studio.example"
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Kolkata") ?? .current
        draft.date = calendar.date(from: DateComponents(year: 2026, month: 11, day: 18, hour: 11, minute: 45)) ?? .now
        draft.start = draft.date
        draft.end = draft.start.addingTimeInterval(1800)
        return draft
    }
}
#endif
