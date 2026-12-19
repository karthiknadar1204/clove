import Foundation

enum AttentionStatusMode: String, CaseIterable, Identifiable {
    case nextMeeting, countdown, iconOnly
    var id: String { rawValue }
    var label: String {
        switch self { case .nextMeeting: "Next meeting and countdown"; case .countdown: "Countdown only"; case .iconOnly: "Icon only" }
    }
}

enum AttentionAgendaDensity: String, CaseIterable, Identifiable {
    case comfortable, compact, large
    var id: String { rawValue }
    var label: String { switch self { case .comfortable: "Comfortable"; case .compact: "Compact"; case .large: "Larger text" } }
}

struct AttentionCalendarChoice: Identifiable, Equatable {
    var id: String
    var label: String
    var autoOpen: Bool
}
