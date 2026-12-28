import Foundation

/// Applies source permissions and confirmed associations before canonical grouping.
public enum GoogleAgenda {
    public static func visibleState(_ state: LocalState, applePermission: Bool, connections: [ProviderConnection], associations: [GoogleCalendarAssociation]) -> LocalState {
        var result = state
        let active = Dictionary(uniqueKeysWithValues: connections.filter(\.isActive).map { ($0.id, $0) })
        let writable = active.mapValues { connection -> Set<String> in
            guard !connection.requiresReauthorization, connection.scopes.contains(GoogleScopes.ownedEvents) else { return [] }
            return Set(connection.calendars.lazy.filter { $0.accessRole == "owner" }.map(\.id))
        }
        result.snapshots = state.snapshots.compactMap { snapshot in
            var copy = snapshot
            if let id = GoogleCalendarIdentity.connectionID(sourceID: snapshot.sourceID) {
                guard let connection = active[id], let editableIDs = writable[id] else { return nil }
                for index in copy.calendars.indices {
                    let calendarID = copy.calendars[index].id
                    copy.calendars[index].isSelected = connection.selectedCalendarIDs.contains(calendarID)
                    if !editableIDs.contains(calendarID) { copy.calendars[index].allowsModifications = false }
                }
                for index in copy.events.indices where copy.events[index].canEdit && !editableIDs.contains(copy.events[index].identity.calendarID) {
                    copy.events[index].canEdit = false
                }
                return copy
            }
            guard applePermission else { return nil }
            copy.events = snapshot.events.map { event in
                var event = event
                guard let uid = event.externalUID, !uid.isEmpty,
                      let mapping = associations.first(where: { $0.localSourceID == snapshot.sourceID && $0.localCalendarID == event.identity.calendarID }),
                      let connection = active[mapping.connectionID] else { return event }
                event.reliableIdentity = ProviderOccurrenceIdentity(provider: "google", account: connection.subject, calendar: mapping.googleCalendarID, event: uid, originalStart: event.identity.originalStart)
                return event
            }
            return copy
        }
        result.failures = state.failures.filter { failure in
            guard let id = GoogleCalendarIdentity.connectionID(sourceID: failure.sourceID) else { return applePermission }
            guard let connection = active[id] else { return false }
            return connection.selectedCalendarIDs.contains { calendarID in
                GoogleCalendarIdentity.sourceID(connectionID: id, calendarID: calendarID) == failure.sourceID
            }
        }
        return result
    }
}
