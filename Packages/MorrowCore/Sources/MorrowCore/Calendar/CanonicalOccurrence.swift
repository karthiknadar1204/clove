import Foundation

public struct CanonicalOccurrence: Identifiable, Equatable, Sendable {
    public let records: [CalendarOccurrence]
    public var primary: CalendarOccurrence { records.first(where: \.canEdit) ?? records[0] }
    public var id: String { records.map(\.id).min() ?? primary.id }
    public var writableIdentity: OccurrenceIdentity? { records.first(where: \.canEdit)?.identity }

    public static func merge(_ occurrences: [CalendarOccurrence]) -> [Self] {
        var byID: [String: CalendarOccurrence] = [:]
        for event in occurrences where !event.isCancelled { byID[event.id] = event }
        var groups: [ProviderOccurrenceIdentity: [CalendarOccurrence]] = [:]
        var result: [Self] = []
        for event in byID.values.sorted(by: { $0.id < $1.id }) {
            if let reliable = event.reliableIdentity { groups[reliable, default: []].append(event) }
            else { result.append(Self(records: [event])) }
        }
        result += groups.values.map { Self(records: $0) }
        return result.sorted { ($0.primary.span.start ?? .distantPast, $0.id) < ($1.primary.span.start ?? .distantPast, $1.id) }
    }
}
