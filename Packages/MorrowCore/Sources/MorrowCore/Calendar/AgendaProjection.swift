import Foundation

public struct AgendaProjection: Sendable {
    public let state: LocalState
    public init(state: LocalState) { self.state = state }

    public func occurrence(containing identity: OccurrenceIdentity) -> CanonicalOccurrence? {
        state.visible.first { event in
            event.records.contains { $0.identity == identity }
        }
    }

    public func on(_ day: LocalDay, timeZone: TimeZone = .current) -> [CanonicalOccurrence] {
        state.visible.filter { $0.primary.span.overlaps(day: day, in: timeZone) }.sorted {
            if $0.primary.span.isAllDay != $1.primary.span.isAllDay { return $0.primary.span.isAllDay }
            return ($0.primary.span.start ?? .distantPast, $0.id) < ($1.primary.span.start ?? .distantPast, $1.id)
        }
    }

    public func links(for occurrence: CanonicalOccurrence) -> [MeetingURL] {
        let overrides = occurrence.records.compactMap { state.localLinks[$0.id] }
        if !overrides.isEmpty { return overrides.filter(\.canOpenInBrowser) }
        return MeetLinks.discover(structured: occurrence.records.flatMap(\.links), location: occurrence.records.map(\.location).joined(separator: "\n"), notes: occurrence.records.map(\.notes).joined(separator: "\n"))
    }
    public func link(for occurrence: CanonicalOccurrence) -> MeetingURL? {
        let links = links(for: occurrence)
        if let chosen = occurrence.records.compactMap({ state.chosenLinks[$0.id] }).first(where: { links.contains($0) }) { return chosen }
        return links.first(where: \.isGoogleMeet) ?? links.first
    }

    public func nextCall(now: Date) -> CanonicalOccurrence? {
        state.visible.first {
            guard case .timed(_, let end, _) = $0.primary.span, end > now else { return false }
            return links(for: $0).contains(where: \.isGoogleMeet)
        }
    }

    public func search(_ query: String) -> [CanonicalOccurrence] {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !term.isEmpty else { return state.visible }
        return state.visible.filter {
            [$0.primary.title, $0.primary.location, $0.primary.notes].contains(where: { $0.localizedStandardContains(term) })
        }
    }
}
