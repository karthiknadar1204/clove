import Foundation

public struct AttentionJournal: Codable, Equatable, Sendable {
    public private(set) var records: [AttentionOccurrenceRecord] = []
    public private(set) var notificationClaims: [AttentionClaim] = []
    public private(set) var fullScreenClaims: [AttentionClaim] = []
    public private(set) var autoOpenClaims: [AttentionClaim] = []
    public private(set) var manualOpenClaims: [AttentionManualOpenClaim] = []
    private var allowedActionIDs = Set<String>()
    private static let retention: TimeInterval = 30 * 86400
    public init() {}

    private enum CodingKeys: String, CodingKey { case records, notificationClaims, fullScreenClaims, autoOpenClaims, manualOpenClaims }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        records = try values.decode([AttentionOccurrenceRecord].self, forKey: .records)
        notificationClaims = try values.decode([AttentionClaim].self, forKey: .notificationClaims)
        fullScreenClaims = try values.decode([AttentionClaim].self, forKey: .fullScreenClaims)
        autoOpenClaims = try values.decode([AttentionClaim].self, forKey: .autoOpenClaims)
        manualOpenClaims = try values.decodeIfPresent([AttentionManualOpenClaim].self, forKey: .manualOpenClaims) ?? []
        let ids = Set(records.map(\.id))
        guard ids.count == records.count, records.allSatisfy({ !$0.id.isEmpty && !$0.aliases.isEmpty && $0.end > $0.start }),
              notificationClaims.allSatisfy({ $0.kind == .notification && ids.contains($0.recordID) }),
              fullScreenClaims.allSatisfy({ $0.kind == .fullScreen && ids.contains($0.recordID) }),
              autoOpenClaims.allSatisfy({ $0.kind == .autoOpen && ids.contains($0.recordID) }) else {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Invalid attention journal"))
        }
    }

    public static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.records == rhs.records && lhs.notificationClaims == rhs.notificationClaims &&
        lhs.fullScreenClaims == rhs.fullScreenClaims && lhs.autoOpenClaims == rhs.autoOpenClaims && lhs.manualOpenClaims == rhs.manualOpenClaims
    }

    public mutating func reconcile(events: [AttentionEvent], preferences: AttentionPreferences, now: Date,
                                   licensed: Bool, notificationsAllowed: Bool) throws -> AttentionPlan {
        _ = try preferences.validated()
        let events = coalesced(try events.map { try $0.validated() })
        var plan = AttentionPlan()
        var next: [Date] = []
        allowedActionIDs = []
        for event in events.sorted(by: { ($0.start, $0.id) < ($1.start, $1.id) }) {
            let index = resolve(event: event, now: now)
            let row = records[index]
            guard licensed, event.fresh, event.end > now else { continue }
            next += [event.start, event.end].filter { $0 > now }
            if !preferences.paused, !row.muted, !row.dismissed, let date = event.reminderDate(leadMinutes: preferences.leadMinutes) {
                let fire = row.snoozedUntil ?? date
                if preferences.systemEnabled && notificationsAllowed {
                    let item = ensureClaim(kind: .notification, record: row, fireDate: fire)
                    let claim = notificationClaims.first { $0.id == item.id }!
                    if fire > now && [.pending, .enqueued].contains(claim.state) {
                        plan.notifications.append(item); allowedActionIDs.insert(item.id); next.append(fire)
                    } else if fire <= now && now <= fire.addingTimeInterval(60) {
                        if claim.state == .pending { plan.notifications.append(item); allowedActionIDs.insert(item.id) }
                        else if claim.state == .enqueued { plan.retainedNotificationIDs.insert(item.id) }
                        next.append(fire.addingTimeInterval(60.001))
                    }
                }
                if preferences.fullScreen {
                    let item = ensureClaim(kind: .fullScreen, record: row, fireDate: fire)
                    let claim = fullScreenClaims.first { $0.id == item.id }!
                    if claim.state == .pending && now <= fire.addingTimeInterval(60) {
                        plan.fullScreen.append(item); allowedActionIDs.insert(item.id)
                        if fire > now { next.append(fire) }
                    }
                }
            }
            if !event.isAllDay, event.meetURL?.isGoogleMeet == true && !preferences.autoOpenCalendars.isDisjoint(with: event.calendarKeys),
               now <= event.start.addingTimeInterval(60),
               !autoOpenClaims.contains(where: { $0.recordID == row.id && $0.state != .pending }),
               !manualOpenClaims.contains(where: { !$0.aliases.isDisjoint(with: row.aliases) }) {
                var item = ensureClaim(kind: .autoOpen, record: row, fireDate: event.start)
                item.countdownDate = preferences.cancelCountdown ? event.start.addingTimeInterval(-10) : nil
                plan.autoOpen.append(item); allowedActionIDs.insert(item.id)
                if item.fireDate > now { next.append(item.fireDate) }
                if let countdown = item.countdownDate, countdown > now { next.append(countdown) }
            }
        }
        let retained = Set(plan.notifications.map(\.id)).union(plan.retainedNotificationIDs)
        plan.cancelledNotificationIDs = Set(notificationClaims.map(\.id)).subtracting(retained)
        prune(now: now)
        plan.notifications.sort { ($0.fireDate, $0.id) < ($1.fireDate, $1.id) }
        plan.fullScreen.sort { ($0.fireDate, $0.id) < ($1.fireDate, $1.id) }
        plan.autoOpen.sort { ($0.fireDate, $0.id) < ($1.fireDate, $1.id) }
        plan.nextWake = next.filter { $0 > now }.min()
        return plan
    }

    @discardableResult
    public mutating func claim(_ action: AttentionAction, now: Date) -> Bool {
        guard allowedActionIDs.contains(action.id), let row = record(id: action.recordID), row.start == action.start,
              row.end > now else { return false }
        switch action.kind {
        case .notification:
            guard let index = notificationClaims.firstIndex(where: { $0.id == action.id }),
                  notificationClaims[index].eventStart == row.start else { return false }
            if notificationClaims[index].state == .enqueued { return action.fireDate > now }
            guard notificationClaims[index].state == .pending, now <= action.fireDate.addingTimeInterval(60) else { return false }
            notificationClaims[index].state = .enqueued; notificationClaims[index].claimedAt = now
        case .fullScreen:
            guard action.fireDate <= now, now <= action.fireDate.addingTimeInterval(60),
                  let index = fullScreenClaims.firstIndex(where: { $0.id == action.id }), fullScreenClaims[index].state == .pending else { return false }
            fullScreenClaims[index].state = .claimed; fullScreenClaims[index].claimedAt = now
        case .autoOpen:
            guard action.fireDate <= now, now <= action.start.addingTimeInterval(60),
                  !autoOpenClaims.contains(where: { $0.recordID == row.id && $0.state != .pending }),
                  !manualOpenClaims.contains(where: { !$0.aliases.isDisjoint(with: row.aliases) }),
                  let index = autoOpenClaims.firstIndex(where: { $0.id == action.id }) else { return false }
            autoOpenClaims[index].state = .claimed; autoOpenClaims[index].claimedAt = now
        }
        return true
    }

    @discardableResult
    public mutating func markNotificationEnqueued(token: String, now: Date) -> Bool {
        guard let action = action(token: token), action.kind == .notification else { return false }
        return claim(action, now: now)
    }

    @discardableResult
    public mutating func markNotificationDelivered(token: String, now: Date) -> Bool {
        guard let index = notificationClaims.firstIndex(where: { $0.id == token }) else { return false }
        notificationClaims[index].state = .delivered
        notificationClaims[index].claimedAt = notificationClaims[index].claimedAt ?? now
        return true
    }

    @discardableResult
    public mutating func markAutoOpenResult(token: String, opened: Bool) -> Bool {
        guard let index = autoOpenClaims.firstIndex(where: { $0.id == token }), autoOpenClaims[index].state == .claimed else { return false }
        autoOpenClaims[index].state = opened ? .opened : .failed
        return true
    }

    public func record(id: String) -> AttentionOccurrenceRecord? { records.first { $0.id == id } }
    public func record(aliases: Set<String>) -> AttentionOccurrenceRecord? { records.first { !$0.aliases.isDisjoint(with: aliases) } }

    public func action(token: String) -> AttentionAction? {
        guard let value = (notificationClaims + fullScreenClaims + autoOpenClaims).first(where: { $0.id == token }),
              let row = record(id: value.recordID), value.eventStart == row.start else { return nil }
        return action(value, record: row)
    }

    @discardableResult
    public mutating func snooze(recordID: String, minutes: Int, now: Date) -> Bool {
        guard AttentionPreferences.snoozeTimes.contains(minutes), let index = records.firstIndex(where: { $0.id == recordID }),
              !records[index].muted else { return false }
        let fire = now.addingTimeInterval(Double(minutes) * 60)
        guard fire < records[index].end else { return false }
        records[index].snoozedUntil = fire; records[index].dismissed = false; records[index].interactionAt = now
        allowedActionIDs = []; return true
    }

    @discardableResult
    public mutating func dismiss(recordID: String, now: Date) -> Bool {
        guard let index = records.firstIndex(where: { $0.id == recordID }) else { return false }
        records[index].dismissed = true; records[index].interactionAt = now; allowedActionIDs = []; return true
    }

    @discardableResult
    public mutating func mute(recordID: String, now: Date) -> Bool {
        guard let index = records.firstIndex(where: { $0.id == recordID }) else { return false }
        records[index].muted = true; records[index].interactionAt = now; allowedActionIDs = []; return true
    }

    @discardableResult
    public mutating func cancelAutoOpen(recordID: String, now: Date) -> Bool {
        guard let row = record(id: recordID), !autoOpenClaims.contains(where: { $0.recordID == recordID && $0.state != .pending }) else { return false }
        let item = ensureClaim(kind: .autoOpen, record: row, fireDate: row.start)
        guard let index = autoOpenClaims.firstIndex(where: { $0.id == item.id }) else { return false }
        autoOpenClaims[index].state = .cancelled; autoOpenClaims[index].claimedAt = now; allowedActionIDs.remove(item.id)
        return true
    }

    @discardableResult
    public mutating func recordManualOpen(aliases: Set<String>, now: Date) -> Bool {
        guard !aliases.isEmpty else { return false }
        let last = records.filter { !$0.aliases.isDisjoint(with: aliases) }.map(\.end).max() ?? now
        if extendManualClaims(aliases: aliases, until: max(now, last).addingTimeInterval(Self.retention)) {
            allowedActionIDs = []; return false
        }
        manualOpenClaims.append(.init(id: UUID().uuidString, aliases: aliases, openedAt: now,
                                     retainUntil: max(now, last).addingTimeInterval(Self.retention)))
        allowedActionIDs = []; return true
    }

    @discardableResult
    public mutating func mergeAliases(_ aliases: Set<String>, now: Date) -> Bool {
        guard !aliases.isEmpty, aliases.allSatisfy({ !$0.isEmpty }) else { return false }
        let index = uniteRecords(aliases: aliases)
        let knownAliases = index.map { records[$0].aliases } ?? aliases
        let until = max(now, index.map { records[$0].end } ?? now).addingTimeInterval(Self.retention)
        let manual = extendManualClaims(aliases: knownAliases, until: until)
        if index != nil || manual { allowedActionIDs = []; return true }
        return false
    }

    private mutating func extendManualClaims(aliases: Set<String>, until: Date) -> Bool {
        let matches = manualOpenClaims.indices.filter { !manualOpenClaims[$0].aliases.isDisjoint(with: aliases) }
        guard !matches.isEmpty else { return false }
        let expanded = matches.reduce(aliases) { $0.union(manualOpenClaims[$1].aliases) }
        for index in matches {
            manualOpenClaims[index].aliases = expanded
            manualOpenClaims[index].retainUntil = max(manualOpenClaims[index].retainUntil, until)
        }
        return true
    }

    private func coalesced(_ events: [AttentionEvent]) -> [AttentionEvent] {
        var groups: [(aliases: Set<String>, members: [AttentionEvent])] = []
        for event in events {
            let matches = groups.indices.filter { !groups[$0].aliases.isDisjoint(with: event.aliases) }
            var aliases = event.aliases
            var members = [event]
            for index in matches.reversed() {
                let group = groups.remove(at: index)
                aliases.formUnion(group.aliases)
                members += group.members
            }
            groups.append((aliases, members))
        }
        return groups.map { group in
            let ordered = group.members.sorted {
                if $0.fresh != $1.fresh { return $0.fresh }
                return ($0.start, $0.id) < ($1.start, $1.id)
            }
            var selected = ordered[0]
            selected.aliases = group.aliases
            selected.calendarKeys = ordered.filter { $0.fresh == selected.fresh }.reduce(into: []) { $0.formUnion($1.calendarKeys) }
            return selected
        }
    }

    private mutating func resolve(event: AttentionEvent, now: Date) -> Int {
        guard let index = uniteRecords(aliases: event.aliases) else {
            records.append(.init(id: UUID().uuidString, aliases: event.aliases, eventID: event.id, start: event.start,
                                 end: event.end, createdAt: now, interactionAt: nil, snoozedUntil: nil, dismissed: false, muted: false,
                                 reminder: event.reminder))
            _ = extendManualClaims(aliases: event.aliases, until: event.end.addingTimeInterval(Self.retention))
            return records.count - 1
        }
        if records[index].start != event.start || records[index].reminder != event.reminder {
            records[index].snoozedUntil = nil; records[index].dismissed = false; records[index].interactionAt = nil
        }
        records[index].reminder = event.reminder
        records[index].start = event.start; records[index].end = event.end; records[index].eventID = event.id
        _ = extendManualClaims(aliases: records[index].aliases, until: event.end.addingTimeInterval(Self.retention))
        return index
    }

    private mutating func uniteRecords(aliases: Set<String>) -> Int? {
        let matches = records.indices.filter { !records[$0].aliases.isDisjoint(with: aliases) }
        guard !matches.isEmpty else { return nil }
        let old = matches.map { records[$0] }
        let survivor = old.min { ($0.createdAt, $0.id) < ($1.createdAt, $1.id) }!
        let interacted = old.filter { $0.interactionAt != nil }.max { $0.interactionAt! < $1.interactionAt! }
        var result = interacted ?? survivor
        result.id = survivor.id; result.createdAt = survivor.createdAt
        result.aliases = old.reduce(aliases) { $0.union($1.aliases) }
        result.muted = old.contains { $0.muted }
        let ids = Set(old.map(\.id))
        records.removeAll { ids.contains($0.id) }; records.append(result)
        for index in notificationClaims.indices where ids.contains(notificationClaims[index].recordID) { notificationClaims[index].recordID = result.id }
        for index in fullScreenClaims.indices where ids.contains(fullScreenClaims[index].recordID) { fullScreenClaims[index].recordID = result.id }
        for index in autoOpenClaims.indices where ids.contains(autoOpenClaims[index].recordID) { autoOpenClaims[index].recordID = result.id }
        return records.count - 1
    }

    private mutating func ensureClaim(kind: AttentionActionKind, record: AttentionOccurrenceRecord, fireDate: Date) -> AttentionAction {
        let existing = claims(kind).filter { $0.recordID == record.id && $0.eventStart == record.start && $0.fireDate == fireDate }
        if let value = existing.max(by: { rank($0.state) < rank($1.state) }) { return action(value, record: record) }
        let value = AttentionClaim(id: "morrow-meeting-" + UUID().uuidString, recordID: record.id, kind: kind,
                                   eventStart: record.start, fireDate: fireDate, state: .pending, claimedAt: nil)
        switch kind {
        case .notification: notificationClaims.append(value)
        case .fullScreen: fullScreenClaims.append(value)
        case .autoOpen: autoOpenClaims.append(value)
        }
        return action(value, record: record)
    }

    private func claims(_ kind: AttentionActionKind) -> [AttentionClaim] {
        switch kind { case .notification: notificationClaims; case .fullScreen: fullScreenClaims; case .autoOpen: autoOpenClaims }
    }
    private func action(_ value: AttentionClaim, record: AttentionOccurrenceRecord) -> AttentionAction {
        AttentionAction(id: value.id, recordID: record.id, eventID: record.eventID, kind: value.kind, fireDate: value.fireDate,
                        start: record.start, end: record.end, aliases: record.aliases, countdownDate: nil)
    }
    private func rank(_ state: AttentionClaimState) -> Int {
        switch state { case .pending: 0; case .enqueued: 1; case .claimed: 2; case .delivered, .opened, .failed, .cancelled: 3 }
    }
    private mutating func prune(now: Date) {
        let removed = Set(records.filter { row in
            row.end.addingTimeInterval(Self.retention) < now && (row.snoozedUntil ?? .distantPast) <= now &&
            !(notificationClaims + fullScreenClaims + autoOpenClaims).contains { $0.recordID == row.id && $0.fireDate > now }
        }.map(\.id))
        records.removeAll { removed.contains($0.id) }
        notificationClaims.removeAll { removed.contains($0.recordID) }
        fullScreenClaims.removeAll { removed.contains($0.recordID) }
        autoOpenClaims.removeAll { removed.contains($0.recordID) }
        manualOpenClaims.removeAll { $0.retainUntil < now }
    }
}
