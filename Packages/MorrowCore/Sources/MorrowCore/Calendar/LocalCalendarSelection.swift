struct LocalCalendarSelection {
    let sourceIDs: Set<String>
    let selectedKeys: Set<String>?

    init(state: LocalState) {
        let local = state.snapshots.filter { !$0.sourceID.hasPrefix("google/") }
        sourceIDs = Set(local.map(\.sourceID))
        selectedKeys = local.isEmpty ? nil : Set(local.flatMap(\.calendars).filter(\.isSelected).map(\.key))
    }
}
