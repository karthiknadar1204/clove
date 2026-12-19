public enum MainTab: String, CaseIterable, Sendable, Identifiable {
    case meetings = "Meetings"
    case calendar = "Calendar"
    case rooms = "Saved links"

    public var id: Self { self }
    public var screen: ScreenID {
        switch self {
        case .meetings: .today
        case .calendar: .month
        case .rooms: .rooms
        }
    }
    public var symbol: String {
        switch self {
        case .meetings: "list.bullet.rectangle"
        case .calendar: "calendar"
        case .rooms: "bookmark"
        }
    }
}
