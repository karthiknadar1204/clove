#if DEBUG
import Foundation
import MorrowCore

@MainActor
enum NativeSchedulingAcceptanceProbe {
    static func google(session: ShellSession, to output: URL, testGuest: String? = nil) async {
        var checks: [String: Bool] = [:]
        var errors: [String] = []
        var invitationObservation: [String: Any] = ["requested": false]
        let marker = "Morrow Phase08 acceptance " + String(UUID().uuidString.prefix(8))
        var cleanup: [(GoogleEventRecord, GoogleEventDraft)] = []
        var service: GoogleWorkspaceService?
        var store: LocalStore?
        var previousDraft: GoogleEventDraft?
        do {
            guard !session.isControlledTest, session.license?.canUseApp == true,
                  session.license?.fixture == false, session.license?.unlockedFixture == false,
                  let providers = session.providers, let localStore = session.local?.store,
                  let account = providers.connections.first(where: { $0.isActive && $0.scopes.contains(GoogleScopes.ownedEvents) }),
                  let calendar = account.calendars.first(where: { $0.accessRole == "owner" && $0.supportsMeet == true }),
                  let live = providers.makeGoogleService(store: localStore, client: GoogleWorkspaceAPI()) else { throw ProviderError.configuration }
            service = live; store = localStore; previousDraft = try await localStore.googleDraft()
            let zone = "America/New_York"
            let day = try LocalDay(year: 2027, month: 3, day: 13)
            guard case .valid(let start) = ZonedDateResolver.resolve(day: day, hour: 9, minute: 0, timeZoneID: zone) else { throw SchedulingError.invalidTime }
            let rule = RecurrenceRule(frequency: .daily, end: .count(3))
            let span = EventSpan.timed(start: start, end: start.addingTimeInterval(1800), timeZoneID: zone)
            let arguments = ProcessInfo.processInfo.arguments
            let guestIndex = arguments.firstIndex(of: "--test-guest-email")
            let guest = testGuest ?? guestIndex.flatMap { arguments.indices.contains($0 + 1) ? arguments[$0 + 1] : nil }
            var draft = try GoogleEventDraft(connectionID: account.id, calendarID: calendar.id, title: marker + " DST series", start: start, end: start.addingTimeInterval(1800), timeZoneID: zone,
                                             guests: guest.map { [$0] } ?? [], invitationsConfirmed: guest != nil,
                                             scheduling: GoogleScheduleFields(span: span, location: "Disposable acceptance data", notes: "Created by an explicit native acceptance check.", recurrenceRules: [try rule.googleRule(start: start, timeZoneID: zone)], scope: .series)).validated()
            var created = try await live.saveScheduledEvent(draft: draft)
            guard created.state == .succeeded, var master = created.event else { throw ProviderError.unknownOutcome }
            cleanup.append((master, draft))
            checks["real_recurring_event_saved"] = master.recurrence?.isEmpty == false && master.organizer?.isSelf == true
            checks["invitation_request_accepted"] = guest == nil || created.invitationRequestAccepted == true
            for _ in 0..<3 where created.meetLink == nil {
                try await Task.sleep(for: .seconds(1))
                created = try await live.reconcile(operationID: created.id)
            }
            checks["real_meet_conference_ready"] = created.meetLink != nil
            master = try await live.loadEvent(connectionID: account.id, calendarID: calendar.id, eventID: master.id)
            cleanup[0] = (master, draft)
            let eventUID = master.iCalUID.flatMap { $0.isEmpty ? nil : $0 }
            checks["real_event_uid_present"] = eventUID != nil
            if let guest {
                checks["host_attendee_persisted"] = master.attendees?.contains { $0.email?.lowercased() == guest.lowercased() } == true
            }
            let window = LoadedWindow(start: start.addingTimeInterval(-3600), end: start.addingTimeInterval(4 * 86400))
            let snapshots = Dictionary(uniqueKeysWithValues: try await localStore.state().snapshots.filter { $0.sourceID.hasPrefix("google/") }.map { ($0.sourceID, $0.windows) })
            let coverage = try await live.conflictCoverage(connectionID: account.id, window: window)
            checks["requested_future_window_does_not_replace_agenda"] = Dictionary(uniqueKeysWithValues: try await localStore.state().snapshots.filter { $0.sourceID.hasPrefix("google/") }.map { ($0.sourceID, $0.windows) }) == snapshots
            let primary = coverage.first { $0.calendarID == calendar.id }
            let instances = (primary?.events ?? []).filter { eventUID != nil && $0.externalUID == eventUID }.sorted { ($0.span.start ?? .distantPast) < ($1.span.start ?? .distantPast) }
            checks["google_expands_three_dst_occurrences"] = instances.count == 3
            var gregorian = Calendar(identifier: .gregorian); gregorian.timeZone = TimeZone(identifier: zone)!
            checks["google_keeps_nine_am_across_dst"] = instances.count == 3 && instances.allSatisfy { $0.span.start.map { gregorian.component(.hour, from: $0) == 9 } == true }
            checks["dst_changes_utc_offset"] = instances.count == 3 && instances.first?.span.start.map { gregorian.timeZone.secondsFromGMT(for: $0) } != instances.last?.span.start.map { gregorian.timeZone.secondsFromGMT(for: $0) }
            let report = ConflictChecker.check(span: span, expected: coverage.map(\.key), coverage: coverage, now: .now)
            checks["real_future_conflict_detected"] = eventUID != nil && report.isComplete && report.overlaps.contains { $0.externalUID == eventUID }
            if let guest {
                checks["invited_calendar_copy_observed"] = false
                invitationObservation = ["requested": true, "uid_available": eventUID != nil, "inconclusive": true,
                                         "includes_hidden_invitations": true, "series_identity_only": true,
                                         "organizer_identity_available": master.organizer?.email?.isEmpty == false,
                                         "poll_limit_seconds": 30, "poll_attempts": 0, "elapsed_seconds": 0]
                if let guestAccount = providers.connections.first(where: { $0.email.lowercased() == guest.lowercased() && $0.isActive }) {
                    invitationObservation["guest_account_connected"] = true
                    invitationObservation["selected_calendar_count"] = guestAccount.selectedCalendarIDs.count
                    if let eventUID, let organizer = master.organizer?.email, !organizer.isEmpty {
                        let transport = GuestInvitationTransport(uid: eventUID, organizer: organizer, guest: guest)
                        if let reader = providers.makeGoogleService(store: localStore, client: GoogleWorkspaceAPI(transport: transport)) {
                            let result = await observeGuestInvitation(service: reader, transport: transport, connectionID: guestAccount.id, window: window)
                            checks["invited_calendar_copy_observed"] = result.observed
                            invitationObservation.merge(result.metadata) { _, new in new }
                            errors.append(contentsOf: result.errors)
                        }
                    }
                } else { invitationObservation["guest_account_connected"] = false }
            }
            if let first = instances.first {
                let instance = try await live.loadEvent(connectionID: account.id, calendarID: calendar.id, eventID: first.identity.providerEventID)
                let movedStart = start.addingTimeInterval(900)
                let movedSpan = EventSpan.timed(start: movedStart, end: movedStart.addingTimeInterval(1800), timeZoneID: zone)
                var edit = draft; edit.start = movedStart; edit.end = movedStart.addingTimeInterval(1800); edit.title = marker + " changed occurrence"
                edit.scheduling = GoogleScheduleFields(span: movedSpan, location: "Disposable acceptance data", notes: "Single occurrence edited.", scope: .occurrence)
                let result = try await live.saveScheduledEvent(draft: edit, target: instance)
                let fresh = try await live.loadEvent(connectionID: account.id, calendarID: calendar.id, eventID: instance.id)
                checks["real_single_occurrence_edit"] = result.state == .succeeded && fresh.start?.instant() == movedStart && fresh.id == instance.id && fresh.originalStartTime == instance.originalStartTime && fresh.recurringEventId == master.id
                var stale = edit; stale.title += " stale attempt"
                do { _ = try await live.saveScheduledEvent(draft: stale, target: instance); checks["stale_version_refused"] = false }
                catch ProviderError.changedEvent { checks["stale_version_refused"] = true }
            }
            if instances.count > 1 {
                let second = try await live.loadEvent(connectionID: account.id, calendarID: calendar.id, eventID: instances[1].identity.providerEventID)
                var cancel = draft; cancel.scheduling?.scope = .occurrence; cancel.scheduling?.recurrenceRules = []
                let removed = try await live.deleteScheduledEvent(draft: cancel, target: second)
                let confirmed = try await live.reconcile(operationID: removed.id)
                checks["real_single_occurrence_cancellation"] = confirmed.state == .succeeded
                let stillThere = try await live.loadEvent(connectionID: account.id, calendarID: calendar.id, eventID: master.id)
                checks["single_cancellation_keeps_master"] = stillThere.id == master.id
            }
            master = try await live.loadEvent(connectionID: account.id, calendarID: calendar.id, eventID: master.id)
            draft.title = marker + " changed series"
            let changedSeries = try await live.saveScheduledEvent(draft: draft, target: master)
            checks["real_entire_series_edit"] = changedSeries.state == .succeeded && changedSeries.eventID == master.id
            if let updated = changedSeries.event { cleanup[0] = (updated, draft) }
            let allDayStart = try LocalDay(year: 2027, month: 4, day: 5)
            let allDayEnd = try LocalDay(year: 2027, month: 4, day: 7)
            let calendarZone = calendar.timeZoneID ?? "UTC"
            let allDaySpan = EventSpan.allDay(start: allDayStart, exclusiveEnd: allDayEnd, timeZoneID: calendarZone)
            var allDay = try GoogleEventDraft(connectionID: account.id, calendarID: calendar.id, title: marker + " all day", start: allDaySpan.start!, end: allDaySpan.end!, timeZoneID: calendarZone,
                                              scheduling: GoogleScheduleFields(span: allDaySpan, location: "Disposable acceptance data", notes: "No Meet or invitations requested.", conference: .none)).validated()
            let savedAllDay = try await live.saveScheduledEvent(draft: allDay)
            guard let allDayEvent = savedAllDay.event, savedAllDay.state == .succeeded else { throw ProviderError.unknownOutcome }
            cleanup.append((allDayEvent, allDay))
            checks["real_all_day_exclusive_end_and_no_meet"] = allDayEvent.start?.day() == allDayStart && allDayEvent.end?.day() == allDayEnd && allDayEvent.meetLink == nil
            allDay.title += " edited"
            let editedAllDay = try await live.saveScheduledEvent(draft: allDay, target: allDayEvent)
            checks["real_all_day_edit"] = editedAllDay.state == .succeeded && editedAllDay.eventID == allDayEvent.id
            if let updated = editedAllDay.event { cleanup[1] = (updated, allDay) }
            if let updated = editedAllDay.event {
                allDay.scheduling?.conference = .googleMeet
                var withCall = try await live.saveScheduledEvent(draft: allDay, target: updated)
                for _ in 0..<3 where withCall.meetLink == nil { try await Task.sleep(for: .seconds(1)); withCall = try await live.reconcile(operationID: withCall.id) }
                checks["real_conference_added_to_existing_event"] = withCall.state == .succeeded && withCall.eventID == allDayEvent.id && withCall.meetLink != nil
                if let latest = withCall.event { cleanup[1] = (latest, allDay) }
            }
        } catch { errors.append((error as? ProviderError)?.rawValue ?? (error as? SchedulingError)?.rawValue ?? "native_error") }
        if let service {
            for (event, draft) in cleanup.reversed() {
                do {
                    let fresh = try await service.loadEvent(connectionID: draft.connectionID, calendarID: draft.calendarID, eventID: event.id)
                    let deletion = try await service.deleteScheduledEvent(draft: draft, target: fresh)
                    let confirmed = try await service.reconcile(operationID: deletion.id)
                    checks["cleanup_" + (draft.scheduling?.span.isAllDay == true ? "all_day" : "series")] = confirmed.state == .succeeded
                } catch { errors.append("cleanup_" + ((error as? ProviderError)?.rawValue ?? "error")) }
            }
        }
        if let store {
            do {
                if let current = try await store.googleDraft(), current.title.hasPrefix(marker) { checks["previous_draft_restored"] = try await store.replaceGoogleDraft(previousDraft, expected: current) }
                else { checks["previous_draft_restored"] = try await store.googleDraft() == previousDraft }
            } catch { checks["previous_draft_restored"] = false }
        }
        write(["probe":"phase08-live-google", "checked_at":ISO8601DateFormatter().string(from:.now), "fixture":false,
               "private_contents_recorded":false,"credential_values_recorded":false,"checks":checks,"errors":errors,
               "invitation_observation":invitationObservation,
               "passed":!checks.isEmpty && checks.values.allSatisfy { $0 } && errors.isEmpty], to:output)
    }

    private static func observeGuestInvitation(service: GoogleWorkspaceService, transport: GuestInvitationTransport,
                                              connectionID: String, window: LoadedWindow) async -> (observed: Bool, metadata: [String: Any], errors: [String]) {
        let clock = ContinuousClock()
        let started = clock.now
        let deadline = started.advanced(by: .seconds(30))
        var attempts = 0, completed = 0, failedCalendars = 0
        var observed = false, noSelectedCalendars = false, timedOut = false
        var failures = Set<String>()
        while clock.now < deadline {
            attempts += 1
            do {
                let coverage = try await withThrowingTaskGroup(of: [ConflictCalendarCoverage].self) { group in
                    group.addTask { try await service.conflictCoverage(connectionID: connectionID, window: window) }
                    group.addTask {
                        try await Task.sleep(until: deadline, clock: clock)
                        throw ProviderError.timedOut
                    }
                    defer { group.cancelAll() }
                    guard let value = try await group.next() else { throw ProviderError.cancelled }
                    return value
                }
                completed += 1
                for failure in coverage.compactMap(\.error) {
                    failedCalendars += 1
                    failures.insert("guest_observation_" + failure)
                }
                observed = await transport.observed
                noSelectedCalendars = coverage.isEmpty
                if observed || noSelectedCalendars { break }
                try await Task.sleep(until: min(clock.now.advanced(by: .seconds(2)), deadline), clock: clock)
            } catch {
                let safe = error as? ProviderError ?? (error is CancellationError ? .cancelled : .offline)
                timedOut = safe == .timedOut
                failures.insert("guest_observation_" + safe.rawValue)
                break
            }
        }
        observed = await transport.observed
        let elapsed = started.duration(to: clock.now).components
        return (observed, ["inconclusive": !observed, "poll_attempts": attempts, "completed_polls": completed,
                           "failed_calendar_reads": failedCalendars, "no_selected_calendars": noSelectedCalendars,
                           "read_timed_out": timedOut, "not_observed_before_deadline": !observed && clock.now >= deadline,
                           "elapsed_seconds": Double(elapsed.seconds) + Double(elapsed.attoseconds) / 1e18], failures.sorted())
    }

    static func appleCalendar(session: ShellSession, to output: URL) async {
        var checks: [String: Bool] = [:]
        var errors: [String] = []
        var diagnostics: [String: Any] = [:]
        let actions = AppleCalendarActions()
        let marker = "Morrow Phase08 native Calendar " + String(UUID().uuidString.prefix(8))
        var cleanup: [OccurrenceIdentity] = []
        var seriesCleanup: (window: LoadedWindow, calendarKey: String)?
        func cleanDisposable(window: LoadedWindow, calendarKey: String, label: String,
                             matching predicate: (CalendarOccurrence) -> Bool) async throws -> Int {
            var attempts = 0
            var staleReads = 0
            diagnostics[label + "_attempt_count"] = attempts
            diagnostics[label + "_stale_read_count"] = staleReads
            for _ in 0..<32 {
                let current = try await actions.conflicts(window: window, selected: [calendarKey]).filter(predicate)
                diagnostics[label + "_remaining_count"] = current.count
                guard let occurrence = current.first else { return 0 }
                attempts += 1
                diagnostics[label + "_attempt_count"] = attempts
                do {
                    let fresh = try await actions.load(identity: occurrence.identity)
                    try await actions.delete(details: fresh, scope: .occurrence)
                } catch let error as SchedulingError where error == .notFound || error == .changed {
                    staleReads += 1
                    diagnostics[label + "_stale_read_count"] = staleReads
                    try await Task.sleep(for: .milliseconds(100))
                }
            }
            let remaining = try await actions.conflicts(window: window, selected: [calendarKey]).filter(predicate).count
            diagnostics[label + "_remaining_count"] = remaining
            return remaining
        }
        do {
            guard !session.isControlledTest, session.license?.canUseApp == true,
                  session.license?.fixture == false, session.license?.unlockedFixture == false else { throw SchedulingError.permission }
            guard let calendar = try await actions.calendars().first else { throw SchedulingError.notFound }
            let zone = TimeZone.current
            var gregorian = Calendar(identifier: .gregorian); gregorian.timeZone = zone
            let startDay = gregorian.startOfDay(for: Date().addingTimeInterval(80 * 86400))
            guard let start = gregorian.date(bySettingHour: 10, minute: 0, second: 0, of: startDay) else { throw SchedulingError.invalidTime }
            let priorWindow = LoadedWindow(start: startDay.addingTimeInterval(-86400), end: startDay.addingTimeInterval(20 * 86400))
            let priorPattern = #"^Morrow Phase08 native Calendar [A-F0-9]{8} (timed(?: edited)?|all day|daily series|changed occurrence)$"#
            let prior = try await actions.conflicts(window: priorWindow, selected: [calendar.key])
                .filter { $0.title.range(of: priorPattern, options: .regularExpression) != nil }
            diagnostics["prior_disposable_occurrence_count"] = prior.count
            let remainingPrior = try await cleanDisposable(window: priorWindow, calendarKey: calendar.key, label: "prior_disposable") {
                $0.title.range(of: priorPattern, options: .regularExpression) != nil
            }
            checks["prior_disposable_tests_cleaned"] = remainingPrior == 0
            if remainingPrior != 0 { errors.append("prior_cleanup_limit_reached") }
            let span = EventSpan.timed(start: start, end: start.addingTimeInterval(1800), timeZoneID: zone.identifier)
            let draft = SchedulingDraft(destination: .eventKit(calendarID: calendar.id), title: marker + " timed", span: span,
                                        location: "Disposable acceptance data", conference: .none)
            var event = try await actions.save(draft: draft)
            cleanup.append(event.occurrence.identity)
            checks["real_eventkit_create"] = event.occurrence.canEdit
            let originalIdentity = event.occurrence.identity
            let reopened = try await actions.load(identity: originalIdentity)
            checks["real_eventkit_reopen"] = reopened.occurrence.identity == originalIdentity
            var changed = reopened.draft; changed.title += " edited"
            event = try await actions.save(draft: changed, editing: reopened)
            checks["real_eventkit_edit"] = event.draft.title == changed.title && event.occurrence.identity == originalIdentity
            let window = LoadedWindow(start: start.addingTimeInterval(-3600), end: start.addingTimeInterval(86400))
            let overlaps = try await actions.conflicts(window: window, selected: [calendar.key])
            checks["real_eventkit_future_conflict"] = overlaps.contains { $0.identity == originalIdentity }
            let existingLink = try MeetingURL("https://meet.google.com/abc-defg-hij")
            changed = event.draft; changed.conference = .existing(existingLink)
            event = try await actions.save(draft: changed, editing: event)
            let withLink = try await actions.load(identity: originalIdentity)
            checks["real_eventkit_add_existing_meet"] = event.occurrence.identity == originalIdentity && withLink.occurrence.links.contains(existingLink)
            changed = withLink.draft; changed.conference = .none
            event = try await actions.save(draft: changed, editing: withLink)
            let withoutLink = try await actions.load(identity: originalIdentity)
            checks["real_eventkit_remove_existing_meet"] = event.occurrence.identity == originalIdentity && !withoutLink.occurrence.links.contains(existingLink)

            let day = LocalDay(containing: startDay.addingTimeInterval(5 * 86400), in: zone)
            guard let dayStart = day.date(in: zone),
                  let exclusiveEndDate = gregorian.date(byAdding: .day, value: 2, to: dayStart) else { throw SchedulingError.invalidTime }
            let exclusiveEnd = LocalDay(containing: exclusiveEndDate, in: zone)
            let allDay = SchedulingDraft(destination: .eventKit(calendarID: calendar.id), title: marker + " all day",
                                         span: .allDay(start: day, exclusiveEnd: exclusiveEnd, timeZoneID: zone.identifier), conference: .none)
            let savedAllDay = try await actions.save(draft: allDay)
            cleanup.append(savedAllDay.occurrence.identity)
            let allDayRead = try await actions.load(identity: savedAllDay.occurrence.identity)
            checks["real_eventkit_all_day_exclusive_end"] = allDayRead.draft.span == allDay.span && allDayRead.occurrence.identity == savedAllDay.occurrence.identity
            diagnostics["all_day_flag_preserved"] = allDayRead.draft.span.isAllDay
            diagnostics["all_day_start_preserved"] = allDayRead.draft.span.start == allDay.span.start
            diagnostics["all_day_exclusive_end_preserved"] = allDayRead.draft.span.end == allDay.span.end
            diagnostics["all_day_zone_preserved"] = allDayRead.draft.timeZoneID == allDay.timeZoneID

            let seriesStart = start.addingTimeInterval(10 * 86400)
            let seriesWindow = LoadedWindow(start: seriesStart.addingTimeInterval(-3600), end: seriesStart.addingTimeInterval(4 * 86400))
            let repeating = SchedulingDraft(destination: .eventKit(calendarID: calendar.id), title: marker + " daily series",
                                           span: .timed(start: seriesStart, end: seriesStart.addingTimeInterval(1800), timeZoneID: zone.identifier),
                                           conference: .none, recurrence: RecurrenceRule(frequency: .daily, end: .count(3)))
            let series = try await actions.save(draft: repeating)
            seriesCleanup = (seriesWindow, calendar.key)
            diagnostics["created_series_uid_available"] = series.occurrence.externalUID?.isEmpty == false
            let occurrences = try await actions.conflicts(window: seriesWindow, selected: [calendar.key])
                .filter { $0.title.hasPrefix(marker) }
                .sorted { ($0.span.start ?? .distantPast) < ($1.span.start ?? .distantPast) }
            checks["real_eventkit_three_recurring_occurrences"] = occurrences.count == 3 && occurrences.allSatisfy(\.isRecurring)
            diagnostics["initial_recurring_occurrence_count"] = occurrences.count
            diagnostics["initial_uid_match_count"] = occurrences.filter { $0.externalUID == series.occurrence.externalUID }.count
            if let first = occurrences.first {
                let instance = try await actions.load(identity: first.identity)
                checks["real_eventkit_only_occurrence_scope"] = instance.supportedScopes == [.occurrence] && !instance.recurrenceEditable
                var instanceDraft = instance.draft; instanceDraft.title = marker + " changed occurrence"
                let edited = try await actions.save(draft: instanceDraft, editing: instance, scope: .occurrence)
                let persisted = try JSONDecoder().decode(AppleEventDetails.self, from: JSONEncoder().encode(edited))
                let fresh = try await actions.load(details: persisted)
                checks["real_eventkit_recurring_occurrence_edit"] = fresh.draft.title == instanceDraft.title && edited.occurrence.identity == first.identity
                checks["real_eventkit_recurring_alias_roundtrip"] = persisted.occurrence.identity == first.identity &&
                    persisted.nativeCalendarItemIdentifier == edited.nativeCalendarItemIdentifier && fresh.occurrence.identity == first.identity &&
                    fresh.providerIdentity == edited.providerIdentity
                diagnostics["edited_title_persisted"] = fresh.draft.title == instanceDraft.title
                diagnostics["edited_provider_id_preserved"] = edited.occurrence.identity.providerEventID == first.identity.providerEventID
                diagnostics["edited_physical_provider_id_changed"] = edited.providerIdentity.providerEventID != first.identity.providerEventID
                diagnostics["edited_physical_identity_reloaded"] = fresh.providerIdentity == edited.providerIdentity
                diagnostics["edited_original_start_preserved"] = edited.occurrence.identity.originalStart == first.identity.originalStart
                diagnostics["edited_calendar_preserved"] = edited.occurrence.identity.calendarID == first.identity.calendarID
                diagnostics["edited_account_preserved"] = edited.occurrence.identity.accountID == first.identity.accountID
                diagnostics["edited_fresh_identity_matches_result"] = fresh.occurrence.identity == edited.occurrence.identity
                diagnostics["edited_uid_preserved"] = fresh.occurrence.externalUID == first.externalUID
                let afterEdit = try await actions.conflicts(window: seriesWindow, selected: [calendar.key]).filter { $0.title.hasPrefix(marker) }
                diagnostics["after_edit_occurrence_count"] = afterEdit.count
                diagnostics["after_edit_uid_match_count"] = afterEdit.filter { $0.externalUID == series.occurrence.externalUID }.count
                diagnostics["after_edit_original_first_identity_present"] = afterEdit.contains { $0.identity == first.identity }
            }
            if occurrences.count > 1 {
                let canceledIdentity = occurrences[1].identity
                let instance = try await actions.load(identity: canceledIdentity)
                try await actions.delete(details: instance, scope: .occurrence)
                let remaining = try await actions.conflicts(window: seriesWindow, selected: [calendar.key])
                    .filter { $0.title.hasPrefix(marker) }
                checks["real_eventkit_single_cancellation_keeps_siblings"] = remaining.count == 2 && !remaining.contains { $0.identity.originalStart == canceledIdentity.originalStart }
                diagnostics["after_cancel_occurrence_count"] = remaining.count
                diagnostics["after_cancel_uid_match_count"] = remaining.filter { $0.externalUID == series.occurrence.externalUID }.count
                diagnostics["canceled_original_start_still_present"] = remaining.contains { $0.identity.originalStart == canceledIdentity.originalStart }
            }
        } catch {
            errors.append((error as? SchedulingError)?.rawValue ?? "native_error")
        }
        if let seriesCleanup {
            do {
                let remaining = try await cleanDisposable(window: seriesCleanup.window, calendarKey: seriesCleanup.calendarKey, label: "cleanup_recurring") {
                    $0.title.hasPrefix(marker)
                }
                checks["cleanup_recurring_occurrences"] = remaining == 0
                if remaining != 0 { errors.append("cleanup_series_limit_reached") }
            } catch {
                checks["cleanup_recurring_occurrences"] = false
                errors.append("cleanup_series_" + ((error as? SchedulingError)?.rawValue ?? "native_error"))
            }
        }
        for identity in cleanup.reversed() {
            do {
                let fresh = try await actions.load(identity: identity)
                try await actions.delete(details: fresh, scope: .occurrence)
                do {
                    _ = try await actions.load(identity: identity)
                    checks[identity.originalDay == nil ? "real_eventkit_delete" : "cleanup_all_day"] = false
                } catch SchedulingError.notFound {
                    checks[identity.originalDay == nil ? "real_eventkit_delete" : "cleanup_all_day"] = true
                }
            } catch {
                checks[identity.originalDay == nil ? "real_eventkit_delete" : "cleanup_all_day"] = false
                errors.append("cleanup_" + ((error as? SchedulingError)?.rawValue ?? "native_error"))
            }
        }
        write(["probe": "phase08-live-eventkit", "checked_at": Date().ISO8601Format(), "fixture": false,
               "private_contents_recorded": false, "credential_values_recorded": false,
               "checks": checks, "diagnostics": diagnostics, "errors": errors, "passed": !checks.isEmpty && checks.values.allSatisfy { $0 } && errors.isEmpty], to: output)
    }

    static func reminders(session: ShellSession, to output: URL) async {
        var checks: [String:Bool] = [:]; var error: String?
        let service = NativeAppleReminders()
        do {
            guard !session.isControlledTest, session.license?.canUseApp == true, await service.permission() == .granted else { throw SchedulingError.permission }
            guard let list = try await service.lists().first else { throw SchedulingError.notFound }
            let draft = ReminderDraft(listID:list.id,title:"Morrow Phase08 acceptance — completed test",notes:"Created by an explicit native acceptance check.",dueDate:Date().addingTimeInterval(86400),timeZoneID:TimeZone.current.identifier,priority:5)
            let created = try await service.create(draft:draft)
            checks["real_reminder_create"] = !created.id.isEmpty
            let completed = try await service.setCompleted(item:created,completed:true)
            checks["real_reminder_complete"] = completed.isCompleted && completed.id == created.id
            let restored = try await service.setCompleted(item:completed,completed:false)
            checks["real_reminder_undo"] = !restored.isCompleted && restored.id == created.id
            let final = try await service.setCompleted(item:restored,completed:true)
            checks["test_left_completed"] = final.isCompleted
        } catch let value { error = (value as? SchedulingError)?.rawValue ?? "native_error" }
        write(["probe":"phase08-live-reminders","checked_at":ISO8601DateFormatter().string(from:.now),"fixture":false,"checks":checks,"error":error ?? "","passed":!checks.isEmpty && checks.values.allSatisfy { $0 } && error == nil],to:output)
    }
    private static func write(_ value: [String:Any], to output:URL) {
        if let data = try? JSONSerialization.data(withJSONObject:value,options:[.prettyPrinted,.sortedKeys]) { try? data.write(to:output,options:.atomic) }
    }
}

private actor GuestInvitationTransport: ProviderHTTPTransport {
    private let uid: String
    private let organizer: String
    private let guest: String
    private let base = EphemeralProviderHTTPTransport()
    private(set) var observed = false

    init(uid: String, organizer: String, guest: String) {
        self.uid = uid; self.organizer = organizer.lowercased(); self.guest = guest.lowercased()
    }

    func send(_ request: URLRequest) async throws -> ProviderHTTPResponse {
        guard request.httpMethod == "GET", let original = request.url, original.scheme == "https",
              original.host == "www.googleapis.com", original.path.hasPrefix("/calendar/v3/calendars/"),
              original.path.hasSuffix("/events"), !uid.isEmpty,
              var components = URLComponents(url: original, resolvingAgainstBaseURL: false) else { throw ProviderError.unsupported }
        let replaced = Set(["iCalUID", "showHiddenInvitations", "singleEvents", "showDeleted", "timeMin", "timeMax", "timeZone", "fields"])
        components.queryItems = (components.queryItems ?? []).filter { !replaced.contains($0.name) } + [
            URLQueryItem(name: "iCalUID", value: uid),
            URLQueryItem(name: "showHiddenInvitations", value: "true"),
            URLQueryItem(name: "singleEvents", value: "false"),
            URLQueryItem(name: "showDeleted", value: "false"),
            URLQueryItem(name: "fields", value: "items(id,iCalUID,status,start,end,organizer(email),attendees(email,self)),nextPageToken")
        ]
        guard let url = components.url else { throw ProviderError.invalidEvent }
        var narrowed = request; narrowed.url = url
        let response = try await base.send(narrowed)
        guard response.data.count < 8_000_000, response.url?.scheme == "https", response.url?.host == original.host,
              response.url?.path == original.path else { throw ProviderError.invalidResponse }
        if (200..<300).contains(response.statusCode) {
            struct Page: Decodable { let items: [GoogleEventRecord]? }
            guard let page = try? JSONDecoder().decode(Page.self, from: response.data) else { throw ProviderError.invalidResponse }
            observed = observed || (page.items ?? []).contains { event in
                !event.id.isEmpty && event.iCalUID == uid && event.status != "cancelled" && event.organizer?.email?.lowercased() == organizer
                    && event.attendees?.contains { $0.email?.lowercased() == guest && $0.isSelf == true } == true
            }
        }
        return response
    }
}
#endif
