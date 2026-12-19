import Foundation

/// Applies source permissions and confirmed associations before canonical grouping.
public enum GoogleAgenda {
    public static func visibleState(_ state: LocalState, applePermission: Bool, connections: [ProviderConnection], associations: [GoogleCalendarAssociation]) -> LocalState {
        var result = state
        let active = Dictionary(uniqueKeysWithValues: connections.filter(\.isActive).map { ($0.id, $0) })
        result.snapshots = state.snapshots.compactMap { snapshot in
            var copy = snapshot
            if let id = GoogleCalendarIdentity.connectionID(sourceID: snapshot.sourceID) {
                guard let connection = active[id] else { return nil }
                copy.calendars = copy.calendars.map { var calendar = $0; calendar.isSelected = connection.selectedCalendarIDs.contains(calendar.id); return calendar }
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
