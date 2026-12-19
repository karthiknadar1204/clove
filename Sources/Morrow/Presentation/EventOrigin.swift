import MorrowCore

enum EventOrigin {
    case meetings, calendar, search

    var screen: ScreenID {
        switch self {
        case .meetings: .today
        case .calendar: .month
        case .search: .search
        }
    }

    var backLabel: String {
        switch self {
        case .meetings: "Back to meetings"
        case .calendar: "Back to calendar"
        case .search: "Back to search"
        }
    }
}
