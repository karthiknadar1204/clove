public struct ShellModel: Sendable {
    public var screen: ScreenID = .today
    public var popoverPolicy = PopoverPolicy()
    public var meetingDraft = MeetingDraft()
    public var roomDraft = RoomDraft()

    public init() {}

    public mutating func openAgenda() {
        screen = .today
    }

    public mutating func select(_ tab: MainTab) {
        screen = tab.screen
    }
}
