public struct LocalState: Sendable {
    public var failures: [SourceFailureRecord]
    public var snapshots: [SourceSnapshot]
    public var rooms: [SavedRoom]
    public var hidden: Set<String>
    public var chosenLinks: [String: MeetingURL]
    public var localLinks: [String: MeetingURL]
    public init(snapshots: [SourceSnapshot] = [], rooms: [SavedRoom] = [], hidden: Set<String> = [], localLinks: [String: MeetingURL] = [:], failures: [SourceFailureRecord] = [], chosenLinks: [String: MeetingURL] = [:]) {
        self.chosenLinks = chosenLinks; self.failures = failures; self.snapshots = snapshots; self.rooms = rooms; self.hidden = hidden; self.localLinks = localLinks
    }
    public var visible: [CanonicalOccurrence] {
        let events = snapshots.flatMap { snapshot in
            let selected = Set(snapshot.calendars.filter(\.isSelected).map(\.id))
            return snapshot.events.filter { selected.contains($0.identity.calendarID) && !hidden.contains($0.id) }
        }
        return CanonicalOccurrence.merge(events)
    }
}
