import Foundation

public struct ConflictCalendarCoverage: Equatable, Sendable {
    public let sourceID: String
    public let calendarID: String
    public let window: LoadedWindow
    public let events: [CalendarOccurrence]
    public let checkedAt: Date
    public let error: String?
    public var key: String { sourceID + ":" + calendarID }

    public init(sourceID: String, calendarID: String, window: LoadedWindow, events: [CalendarOccurrence], checkedAt: Date, error: String? = nil) {
        self.sourceID = sourceID
        self.calendarID = calendarID
        self.window = window
        self.events = events
        self.checkedAt = checkedAt
        self.error = error
    }
}

public struct ConflictReport: Equatable, Sendable {
    public let overlaps: [CalendarOccurrence]
    public let missing: [String]
    public let alternatives: [Date]
    public let truncatedAfter: Int?
    public var isComplete: Bool { missing.isEmpty && truncatedAfter == nil }

    public init(overlaps: [CalendarOccurrence], missing: [String], alternatives: [Date], truncatedAfter: Int?) {
        self.overlaps = overlaps
        self.missing = missing
        self.alternatives = alternatives
        self.truncatedAfter = truncatedAfter
    }
}

public enum ConflictChecker {
    public static func check(span: EventSpan, expected: [String], coverage: [ConflictCalendarCoverage], now: Date,
                             excluding: OccurrenceIdentity? = nil) -> ConflictReport {
        guard let request = try? ConflictRequest(span: span, recurrence: nil) else {
            return ConflictReport(overlaps: [], missing: ["Invalid requested interval"], alternatives: [], truncatedAfter: nil)
        }
        return check(request: request, expected: expected, coverage: coverage, now: now, excluding: excluding, scope: .occurrence)
    }

    public static func check(request: ConflictRequest, expected: [String], coverage: [ConflictCalendarCoverage], now: Date,
                             excluding: OccurrenceIdentity?, scope: SchedulingEditScope) -> ConflictReport {
        let expected = Set(expected)
        guard !expected.isEmpty else {
            return ConflictReport(overlaps: [], missing: ["No readable calendars selected"], alternatives: [], truncatedAfter: request.truncatedAfter)
        }
        let selected = coverage.filter { expected.contains($0.key) }
        let fresh = selected.filter {
            $0.error == nil && $0.checkedAt.timeIntervalSince1970.isFinite &&
            now.timeIntervalSince($0.checkedAt) >= 0 && now.timeIntervalSince($0.checkedAt) <= 300 &&
            $0.window.start.timeIntervalSince1970.isFinite && $0.window.end.timeIntervalSince1970.isFinite &&
            $0.window.end > $0.window.start
        }
        let windows = Dictionary(grouping: fresh, by: \.key).mapValues { reads in
            merged(reads.map { $0.window.start..<$0.window.end })
        }
        func covered(_ slots: [Range<Date>], by key: String) -> Bool {
            guard let ranges = windows[key] else { return false }
            return slots.allSatisfy { slot in
                ranges.contains { $0.lowerBound <= slot.lowerBound && slot.upperBound <= $0.upperBound }
            }
        }
        let missing = expected.filter { !covered(request.slots, by: $0) }.sorted()
        var latest: [OccurrenceIdentity: CalendarOccurrence] = [:]
        for item in selected.sorted(by: { $0.checkedAt > $1.checkedAt }) {
            for event in item.events where latest[event.identity] == nil { latest[event.identity] = event }
        }
        var busy: [Range<Date>] = []
        var overlaps: [CalendarOccurrence] = []
        for event in latest.values {
            guard !event.isCancelled, event.isBusy != false, event.span.valid,
                  let start = event.span.start, let end = event.span.end, start < end,
                  !isEdited(event, excluding: excluding, scope: scope) else { continue }
            let interval = start..<end
            busy.append(interval)
            if intersects(request.slots, interval) { overlaps.append(event) }
        }
        overlaps.sort {
            if $0.span.start != $1.span.start { return ($0.span.start ?? .distantPast) < ($1.span.start ?? .distantPast) }
            return $0.id < $1.id
        }
        var alternatives: [Date] = []
        if missing.isEmpty, request.truncatedAfter == nil, !overlaps.isEmpty, let first = request.slots.first {
            let blocked = merged(busy)
            for step in 0..<96 {
                let candidate = first.upperBound.addingTimeInterval(Double(step) * 900)
                guard let slots = request.alternativeSlots(at: candidate),
                      expected.allSatisfy({ covered(slots, by: $0) }),
                      !slots.contains(where: { intersects(blocked, $0) }) else { continue }
                alternatives.append(candidate)
                if alternatives.count == 3 { break }
            }
        }
        return ConflictReport(overlaps: overlaps, missing: missing, alternatives: alternatives, truncatedAfter: request.truncatedAfter)
    }

    private static func isEdited(_ event: CalendarOccurrence, excluding original: OccurrenceIdentity?, scope: SchedulingEditScope) -> Bool {
        guard let original else { return false }
        let id = event.identity
        if id == original { return true }
        return scope == .series && event.seriesID == original.providerEventID && id.sourceID == original.sourceID &&
            id.accountID == original.accountID && id.calendarID == original.calendarID
    }

    private static func merged(_ intervals: [Range<Date>]) -> [Range<Date>] {
        var result: [Range<Date>] = []
        for range in intervals.sorted(by: { $0.lowerBound < $1.lowerBound }) {
            if let last = result.last, last.upperBound >= range.lowerBound {
                result[result.count - 1] = last.lowerBound..<max(last.upperBound, range.upperBound)
            } else {
                result.append(range)
            }
        }
        return result
    }

    private static func intersects(_ ranges: [Range<Date>], _ interval: Range<Date>) -> Bool {
        var low = 0
        var high = ranges.count
        while low < high {
            let middle = (low + high) / 2
            if ranges[middle].upperBound <= interval.lowerBound { low = middle + 1 }
            else { high = middle }
        }
        return low < ranges.count && ranges[low].lowerBound < interval.upperBound
    }
}
