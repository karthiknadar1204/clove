import Foundation
import Observation
import AppKit
import MorrowCore

@Observable
@MainActor
final class SchedulingWorkspace {
    var form = SchedulingForm()
    private(set) var choices: [SchedulingChoice] = []
    private(set) var busy = false
    private(set) var message: String?
    private(set) var failedToOpenEvent = false
    private(set) var conflicts: ConflictReport?
    private(set) var receipt: SchedulingReceipt?
    private(set) var quickCandidates: [QuickAddValue] = []
    private(set) var reminderIndex = EventReminderIndex()
    var onRemindersChanged: (() -> Void)?
    private(set) var hasSavedDraft = false
    @ObservationIgnored private var unmodifiedForm: SchedulingForm?
    enum DraftReplacement {
        case meeting(LocalDay?)
        case quickAdd
        case edit(CanonicalOccurrence)
    }
    private(set) var draftReplacement: DraftReplacement?
    var needsDraftChoice: Bool { draftReplacement != nil }
    var conflictOverride = false
    var editScope = SchedulingEditScope.occurrence
    private(set) var isDeleting = false
    private var googleTarget: GoogleEventRecord?
    private var googleInstance: GoogleEventRecord?
    private var unsupportedSeriesID: String?
    private var deletionScope: SchedulingEditScope?
    var cancellationScope: SchedulingEditScope { deletionScope ?? editScope }
    private var appleTarget: AppleEventDetails?
    private var deleteGoogleTarget: GoogleEventRecord?
    private var deleteAppleTarget: AppleEventDetails?
    private var originalIdentity: OccurrenceIdentity?
    private var operation: GoogleCreationOperation?
    private var applePendingOperationID: String?
    private var appleOperation: AppleSchedulingIntent?
    var acknowledgeAppleResult = false
    private var service: GoogleWorkspaceService?
    private let apple = AppleCalendarActions()
    private let local: LocalWorkspace
    private let providers: ProviderWorkspace
    private let configuredClient: (any GoogleWorkspaceClient)?
    private let nativeCalendarEnabled: Bool
    private var task: Task<Void, Never>?
    private var saveTask: Task<Void, Never>?
    private var revision: UInt64 = 0
    private var reviewingRevision: UInt64?
    private var reviewedAt: Date?
    private var restoring = true
    private var previousZone = TimeZone.current.identifier
    var onRequest: ((ScreenID) -> Void)?
    var onAppleIdentityChange: ((AppleEventDetails, AppleEventDetails?) async -> Void)?

    init(local: LocalWorkspace, providers: ProviderWorkspace, client: (any GoogleWorkspaceClient)? = nil, nativeCalendarEnabled: Bool = true) {
        self.local = local; self.providers = providers; configuredClient = client; self.nativeCalendarEnabled = nativeCalendarEnabled
    }
    var isEditing: Bool { (googleTarget != nil || appleTarget != nil) && (receipt == nil || hasSavedDraft) }
    var selected: SchedulingChoice? { choices.first { $0.id == destinationID } }
    var canWrite: Bool {
        guard let selected, applePendingOperationID == nil else { return false }
        guard case .google(let id, let calendarID) = selected.destination else { return true }
        guard let account = providers.connections.first(where: { $0.id == id }) else { return false }
        return !account.requiresReauthorization && account.scopes.contains(GoogleScopes.ownedEvents)
            && account.calendars.contains { $0.id == calendarID && $0.accessRole == "owner" }
    }
    var canInvite: Bool { selected?.permitsGuests == true }
    var requiresInvitationConfirmation: Bool {
        guard canInvite else { return false }
        return !guestText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
            (googleTarget?.attendees?.isEmpty == false)
    }
    var invitationConfirmationLabel: String {
        guestText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? "Remove all guests and ask Google to send updates"
            : "I reviewed these guests and want Google to send invitations or updates"
    }
    var canMeet: Bool { selected?.permitsMeet == true }
    var googleOutcomeUnknown: Bool { operation.map { [.sending, .unknown].contains($0.state) } == true }
    var outcomeUnknown: Bool { applePendingOperationID != nil || googleOutcomeUnknown }
    var appleOutcomeUnknown: Bool { applePendingOperationID != nil }
    var canRetryCreate: Bool { operation?.kind == .event && operation.map { [.sending, .unknown, .failed].contains($0.state) } == true }
    var canRepairConference: Bool { operation?.state == .succeeded && operation?.event?.conferenceState == "failure" && operation?.event?.meetLink == nil }
    var supportedScopes: [SchedulingEditScope] {
        if let appleTarget { return appleTarget.supportedScopes }
        if let master = googleTarget?.recurringEventId {
            return unsupportedSeriesID == master ? [.occurrence] : [.occurrence, .series]
        }
        if googleTarget?.recurrence?.isEmpty == false { return googleInstance == nil ? [.series] : [.occurrence, .series] }
        return [.occurrence]
    }
    var canChangeRecurrence: Bool { appleTarget?.recurrenceEditable != false && googleTarget?.recurringEventId == nil }
    var allDayZoneID: String? {
        guard allDay, let selected else { return nil }
        switch selected.destination {
        case .eventKit: return TimeZone.current.identifier
        case .google(let id, let calendarID):
            let calendar = providers.connections.first { $0.id == id }?.calendars.first { $0.id == calendarID }
            return calendar?.timeZoneID.flatMap { TimeZone(identifier: $0)?.identifier }
        }
    }
    var calendarIsSelected: Bool {
        switch selected?.destination {
        case .google(let id, let calendarID):
            return providers.connections.first { $0.id == id }?.selectedCalendarIDs.contains(calendarID) == true
        case .eventKit(let calendarID):
            return local.calendars.contains { $0.sourceID.hasPrefix("eventkit/") && $0.id == calendarID && $0.isSelected }
        case nil: return false
        }
    }
    var cancellationDraft: SchedulingDraft? {
        if let value = deleteAppleTarget { return value.draft }
        guard let event = deleteGoogleTarget, let destination = selected?.destination,
              var value = try? googleValue(event, destination: destination) else { return nil }
        if value.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { value.title = "Untitled event" }
        return value
    }
    var draft: SchedulingDraft? { try? makeDraft() }
    var recurrenceDates: [Date] {
        guard let value = draft, let recurrence = value.recurrence, let start = value.span.start else { return [] }
        return (try? recurrence.occurrences(start: start, timeZoneID: timeZoneID, limit: 8)) ?? []
    }

    struct Recovery {
        let draft: SchedulingStoredState?
        let operations: [GoogleCreationOperation]
        let intents: [AppleSchedulingIntent]

        init(from store: LocalStore) async throws {
            let decoder = JSONDecoder()
            draft = try await store.schedulingPayload().map { try decoder.decode(SchedulingStoredState.self, from: $0) }
            operations = try await store.googleOperations()
            intents = try await store.appleSchedulingOperations().map { try decoder.decode(AppleSchedulingIntent.self, from: $0) }
        }
    }

    func start() async {
        guard let store = local.store else { return }
        do {
            let recovery = try await Recovery(from: store)
            await start(restoring: recovery)
        } catch { local.failedToOpen(error) }
    }

    func start(restoring recovery: Recovery) async {
        guard let store = local.store else { return }
        restoring = true
        unmodifiedForm = nil
        #if DEBUG
        let client: any GoogleWorkspaceClient = ProcessInfo.processInfo.arguments.contains("--google-test-backend") ? DevelopmentGoogleWorkspaceClient() : GoogleWorkspaceAPI()
        #else
        let client: any GoogleWorkspaceClient = GoogleWorkspaceAPI()
        #endif
        service = providers.makeGoogleService(store: store, client: configuredClient ?? client)
        await reloadChoices()
        let operations = recovery.operations
        let intents = recovery.intents
        for operation in operations.reversed() { reminderIndex.apply(operation) }
        for intent in intents.reversed() { reminderIndex.apply(intent) }
        if let state = recovery.draft {
            form = state.form
            form.restoreEndIfNeeded()
            googleTarget = state.googleTarget; appleTarget = state.appleTarget
            editScope = state.editScope; applePendingOperationID = state.applePendingOperationID
            originalIdentity = state.originalIdentity; googleInstance = state.googleInstance
            hasSavedDraft = state.hasSavedDraft ?? true; receipt = state.receipt
            operation = SchedulingOperationRecovery.select(from: operations, storedID: state.operationID)
            if operation == nil, state.receipt == nil, state.googleTarget == nil, hasSavedDraft,
               let value = draft, case .google = value.destination,
               let expected = try? googleDraft(value.validated()) {
                operation = operations.first { $0.draft == expected && $0.kind == .event && $0.state != .succeeded }
            }
            if let operation, operation.state == .succeeded {
                applyOperation(navigate: false)
            }
            if outcomeUnknown { message = "A previous write has an uncertain outcome. Check it before creating anything else." }
        } else {
            setClock(from: date)
            operation = SchedulingOperationRecovery.select(from: operations, storedID: nil)
        }
        appleOperation = intents.first { $0.id == applePendingOperationID } ?? intents.first { [.sending, .unknown].contains($0.state) }
        if let intent = appleOperation {
            if intent.state == .succeeded {
                applePendingOperationID = nil
                if let result = intent.result { completeAppleSave(result, intent: intent) }
            } else if [.sending, .unknown].contains(intent.state) { applePendingOperationID = intent.id }
        }
        if let appleTarget, receipt?.eventID == (appleTarget.nativeCalendarItemIdentifier ?? appleTarget.occurrence.identity.providerEventID) {
            receipt?.localReminder = reminderIndex.reminder(for: appleTarget)
            if let intent = intents.first(where: { $0.state == .succeeded && $0.result == appleTarget }),
               intent.draft == (try? draft?.validated()) {
                markUnmodified()
            }
        }
        if !hasSavedDraft { markUnmodified() }
        previousZone = timeZoneID
        restoring = false
    }
    func reloadChoices() async {
        var values: [SchedulingChoice] = []
        for account in providers.connections where !account.requiresReauthorization && account.scopes.contains(GoogleScopes.ownedEvents) {
            for calendar in account.calendars where calendar.accessRole == "owner" {
                values.append(SchedulingChoice(id: "google/" + account.id + "/" + calendar.id, name: calendar.name == account.email ? account.email : calendar.name + " · " + account.email,
                                               destination: .google(connectionID: account.id, calendarID: calendar.id), permitsGuests: true, permitsMeet: calendar.supportsMeet == true))
            }
        }
        if nativeCalendarEnabled, let calendars = try? await apple.calendars() {
            values += calendars.filter(\.allowsModifications).map { SchedulingChoice(id: "eventkit/" + $0.id, name: $0.name + " · " + $0.sourceName,
                                                                                      destination: .eventKit(calendarID: $0.id), permitsGuests: false, permitsMeet: false) }
        }
        choices = values
        if destinationID.isEmpty, let first = values.first {
            let untouched = !hasSavedDraft
            destinationID = first.id
            chooseDestination()
            if untouched { markUnmodified() }
        }
    }
    func begin(on day: LocalDay? = nil) {
        guard !restoring else { onRequest?(.today); return }
        guard !outcomeUnknown else { message = "Check the uncertain write before changing your draft."; onRequest?(.writeError); return }
        guard !busy else { return }
        cancelDeletion()
        message = nil
        failedToOpenEvent = false
        let draftDay = LocalDay(containing: date, in: TimeZone(identifier: timeZoneID) ?? .current)
        let replacing = isEditing || !quickText.isEmpty || (day != nil && day != draftDay)
        draftReplacement = hasSavedDraft && replacing ? .meeting(day) : nil
        if !hasSavedDraft { resetForm(on: day) }
        onRequest?(.schedule)
        Task { await reloadChoices() }
    }
    func startNew() {
        guard !busy else { return }
        guard !outcomeUnknown else { message = "Check the uncertain write before starting a separate event."; onRequest?(.writeError); return }
        resetForm(on: nil)
        onRequest?(.schedule)
    }
    func replaceDraft() {
        guard let replacement = draftReplacement, !busy, !outcomeUnknown else { return }
        draftReplacement = nil
        switch replacement {
        case .meeting(let day):
            resetForm(on: day)
            onRequest?(.schedule)
        case .quickAdd:
            resetForm(on: nil)
            onRequest?(.quickAdd)
        case .edit(let occurrence):
            openEvent(occurrence)
        }
    }
    func resumeDraft() {
        draftReplacement = nil
        if !quickText.isEmpty { onRequest?(.quickAdd) }
        else { onRequest?(isEditing ? .editing : .schedule) }
    }
    func beginQuickAdd() {
        guard !restoring else { onRequest?(.today); return }
        guard !busy else { return }
        guard !outcomeUnknown else { onRequest?(.writeError); return }
        draftReplacement = hasSavedDraft && quickText.isEmpty ? .quickAdd : nil
        if !hasSavedDraft { resetForm(on: nil) }
        onRequest?(needsDraftChoice ? .schedule : .quickAdd)
    }
    private func markUnmodified() {
        unmodifiedForm = form
        hasSavedDraft = false
        reviewingRevision = nil
        reviewedAt = nil
        conflicts = nil
        conflictOverride = false
    }
    private func resetForm(on day: LocalDay?) {
        let destination = selected?.id ?? choices.first?.id ?? ""
        form = SchedulingForm()
        previousZone = timeZoneID
        destinationID = destination
        draftReplacement = nil
        unsupportedSeriesID = nil
        message = nil
        failedToOpenEvent = false
        quickCandidates = []
        if let day { date = day.date(in: TimeZone(identifier: timeZoneID) ?? .current) ?? date }
        else { setClock(from: date) }
        googleTarget = nil; googleInstance = nil; appleTarget = nil; originalIdentity = nil; operation = nil; receipt = nil
        editScope = .occurrence
        cancelDeletion()
        chooseDestination()
        markUnmodified()
    }
    func chooseDestination() {
        if let selected {
            if !selected.permitsGuests { guestText = ""; invitationsConfirmed = false }
            if !selected.permitsMeet { includeMeet = false }
        }
        inputsChanged()
    }
    func inputsChanged() {
        guard !restoring else { return }
        if let allDayZoneID, timeZoneID != allDayZoneID { timeZoneID = allDayZoneID }
        if timeZoneID != previousZone, let oldZone = TimeZone(identifier: previousZone), let newZone = TimeZone(identifier: timeZoneID) {
            let dates = ZonedDateResolver.calendarDates(start: date, end: endDay, repeatUntil: repeatUntil, from: oldZone, to: newZone)
            form.date = dates.start
            form.endDay = dates.end
            form.repeatUntil = dates.repeatUntil
            previousZone = timeZoneID
        }
        if includeMeet && !existingLink.isEmpty { existingLink = "" }
        if repeatFrequency != "weekly" && !repeatWeekdays.isEmpty { repeatWeekdays = [] }
        revision &+= 1; reviewingRevision = nil; reviewedAt = nil; conflicts = nil; conflictOverride = false
        hasSavedDraft = form != unmodifiedForm
        saveTask?.cancel()
        saveTask = Task { [weak self] in
            do { try await Task.sleep(for: .milliseconds(180)); try await self?.persist() }
            catch is CancellationError {} catch { self?.message = SchedulingError.storage.message }
        }
    }
    func flush() async throws { saveTask?.cancel(); try await persist(); await task?.value }
    private func persist() async throws {
        guard let store = local.store else { throw SchedulingError.storage }
        let state = SchedulingStoredState(form: form, googleTarget: googleTarget, appleTarget: appleTarget, editScope: editScope,
                                          operationID: operation?.id, applePendingOperationID: applePendingOperationID, originalIdentity: originalIdentity, googleInstance: googleInstance, receipt: receipt, hasSavedDraft: hasSavedDraft)
        try await store.saveSchedulingPayload(JSONEncoder().encode(state))
    }
    private func makeDraft() throws -> SchedulingDraft {
        guard let selected, let zone = TimeZone(identifier: timeZoneID) else { throw SchedulingError.invalidDraft }
        guard let span = range.span, form.reminderIssue == nil else { throw SchedulingError.invalidTime }
        let conference: SchedulingConference
        if !existingLink.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { conference = .existing(try MeetingURL(existingLink)) }
        else { conference = includeMeet && canMeet ? .googleMeet : .none }
        var recurrence: RecurrenceRule?
        if repeatFrequency != "none" {
            guard let frequency = RecurrenceRule.Frequency(rawValue: repeatFrequency) else { throw SchedulingError.invalidRecurrence }
            let end: RecurrenceRule.End = repeatByDate ? .until(LocalDay(containing: repeatUntil, in: zone)) : .count(repeatCount)
            recurrence = try RecurrenceRule(frequency: frequency, interval: repeatInterval, weekdays: repeatWeekdays.sorted(), end: end).validated()
        }
        var draft = SchedulingDraft(destination: selected.destination, title: title, span: span, location: location, notes: notes,
                               guests: guestText.split(separator: ",").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty },
                               invitationsConfirmed: invitationsConfirmed, conference: conference, recurrence: recurrence)
        draft.localReminder = form.localReminder
        return draft
    }
    func review() {
        failedToOpenEvent = false
        if outcomeUnknown { message = "Check the saved request before making another change."; onRequest?(.writeError); return }
        guard !busy, canWrite, !outcomeUnknown else { message = "Choose a writable calendar, or reconnect Google with owned-calendar access."; return }
        if let googleTarget, !googleTarget.canEditConference || (googleTarget.meetLink != nil && !canMeet) {
            message = "To keep the existing conference, edit this meeting in Google Calendar."
            return
        }
        message = nil
        do {
            guard !requiresInvitationConfirmation || invitationsConfirmed else { throw SchedulingError.invalidDraft }
            let value = try makeDraft().validated()
            guard let service else { throw SchedulingError.invalidDraft }
            let request = try ConflictRequest(span: value.span, recurrence: canChangeRecurrence ? value.recurrence : nil)
            let requested = revision
            busy = true
            task = Task { [weak self] in
                guard let self else { return }
                defer { busy = false }
                let calendars = local.state.snapshots.flatMap(\.calendars).filter { $0.sourceID.hasPrefix("eventkit/") && $0.isSelected }
                let report = await Self.checkConflicts(request: request, service: service, accounts: providers.connections,
                                                       apple: nativeCalendarEnabled ? apple : nil, calendars: calendars,
                                                       excluding: originalIdentity, scope: editScope)
                guard requested == revision, !Task.isCancelled else { return }
                conflicts = report
                reviewingRevision = requested
                reviewedAt = .now
                try? await persist()
                guard requested == revision, !Task.isCancelled else { return }
                onRequest?(!report.isComplete || !report.overlaps.isEmpty ? .conflict : .review)
            }
        } catch {
            message = (error as? SchedulingError)?.message ?? "Check the time, meeting link, and reviewed guest addresses."
        }
    }

    @concurrent private static func checkConflicts(request: ConflictRequest, service: GoogleWorkspaceService,
                                                   accounts: [ProviderConnection], apple: AppleCalendarActions?,
                                                   calendars: [SourceCalendar], excluding: OccurrenceIdentity?,
                                                   scope: SchedulingEditScope) async -> ConflictReport {
        var coverage: [ConflictCalendarCoverage] = []
        var calendarNames: [String: String] = [:]
        for account in accounts where account.isActive {
            for calendar in account.calendars where account.selectedCalendarIDs.contains(calendar.id) {
                let source = GoogleCalendarIdentity.sourceID(connectionID: account.id, calendarID: calendar.id)
                calendarNames[source + ":" + calendar.id] = calendar.name + " · " + account.email
            }
            for window in request.windows {
                guard !Task.isCancelled else { break }
                guard let reads = try? await service.conflictCoverage(connectionID: account.id, window: window) else { break }
                coverage += reads
            }
        }
        let keys = Set(calendars.map(\.key))
        for calendar in calendars { calendarNames[calendar.key] = calendar.name + " · " + calendar.sourceName }
        if let apple, !keys.isEmpty {
            for window in request.windows {
                guard !Task.isCancelled else { break }
                guard let events = try? await apple.conflicts(window: window, selected: keys) else { continue }
                let grouped = Dictionary(grouping: events) { $0.identity.sourceID + ":" + $0.identity.calendarID }
                coverage += calendars.map { calendar in
                    ConflictCalendarCoverage(sourceID: calendar.sourceID, calendarID: calendar.id, window: window,
                                             events: grouped[calendar.key] ?? [], checkedAt: .now)
                }
            }
        }
        let report = ConflictChecker.check(request: request, expected: Array(calendarNames.keys), coverage: coverage,
                                           now: .now, excluding: excluding, scope: scope)
        return ConflictReport(overlaps: report.overlaps, missing: report.missing.map { calendarNames[$0] ?? $0 },
                              alternatives: report.alternatives, truncatedAfter: report.truncatedAfter)
    }

    func acceptConflicts() { guard reviewingRevision == revision, let reviewedAt, Date().timeIntervalSince(reviewedAt) <= 300 else { review(); return }; conflictOverride = true; onRequest?(.review) }
    func chooseAmbiguousStart(_ value: Date) {
        form.chosenStart = value
        if form.endWasEdited != true { form.suggestEnd() }
        message = nil
    }
    func chooseAmbiguousEnd(_ value: Date) { form.chosenEnd = value; message = nil }
    func chooseAlternative(_ value: Date) {
        guard case let .timed(start, end, _)? = range.span else { return }
        form.setTimedRange(start: value, end: value.addingTimeInterval(end.timeIntervalSince(start)), explicitEnd: true)
        inputsChanged()
        review()
    }
    func save() {
        guard let reviewedAt, Date().timeIntervalSince(reviewedAt) <= 300 else { review(); return }
        guard !busy, reviewingRevision == revision, let conflicts, (conflicts.isComplete && conflicts.overlaps.isEmpty) || conflictOverride, !outcomeUnknown else { message = "Review this draft and its current conflict check before saving."; return }
        do {
            guard !requiresInvitationConfirmation || invitationsConfirmed else { throw SchedulingError.invalidDraft }
            let value = try makeDraft().validated(); busy = true
            task = Task { [weak self] in
                guard let self else { return }; defer { busy = false }
                do {
                    switch value.destination {
                    case .google:
                        guard let service else { throw SchedulingError.storage }
                        operation = try await service.saveScheduledEvent(draft: googleDraft(value), target: googleTarget)
                        applyOperation(); try await persist()
                    case .eventKit:
                        guard nativeCalendarEnabled else { throw SchedulingError.unsupported }
                        try await prepareAppleIntent(value, kind: appleTarget == nil ? "create" : "edit")
                        let result = try await apple.save(draft: value, editing: appleTarget, scope: editScope)
                        try await finishAppleIntent(result)
                        onRequest?(.saved)
                    }
                    local.requestRefresh(); local.onGoogleRefresh?()
                } catch { await classifyAppleFailure(error); message = safe(error); onRequest?(.writeError) }
            }
        } catch { message = safe(error) }
    }
    private func googleDraft(_ value: SchedulingDraft) throws -> GoogleEventDraft {
        guard case .google(let connectionID, let calendarID) = value.destination, let start = value.span.start, let end = value.span.end else { throw SchedulingError.invalidDraft }
        let rules = try value.recurrence.map { [try $0.googleRule(start: start, timeZoneID: value.timeZoneID, allDay: value.span.isAllDay)] } ?? []
        let replace = googleTarget.map { Set(($0.attendees ?? []).compactMap(\.email).map { $0.lowercased() }) != Set(value.guests.map { $0.lowercased() }) } ?? false
        var fields = GoogleScheduleFields(span: value.span, location: value.location, notes: value.notes, conference: value.conference,
                                          recurrenceRules: rules, scope: editScope, replaceGuests: replace)
        fields.localReminder = value.localReminder
        return try GoogleEventDraft(connectionID: connectionID, calendarID: calendarID, title: value.title, start: start, end: end, timeZoneID: value.timeZoneID,
                                    guests: value.guests, invitationsConfirmed: value.invitationsConfirmed, scheduling: fields).validated()
    }
    private func applyOperation(navigate: Bool = true) {
        guard let operation else { return }
        if operation.state != .succeeded { message = operation.failure.flatMap(ProviderError.init(rawValue:))?.message ?? ProviderError.unknownOutcome.message; if navigate { onRequest?(.writeError) }; return }
        if navigate {
            reminderIndex.apply(operation)
            onRemindersChanged?()
        }
        let editorDraft = draft.flatMap { try? googleDraft($0.validated()) }
        let belongsToEditor = SchedulingOperationRecovery.belongsToEditor(operation, destination: selected?.destination, draft: editorDraft, targetID: googleTarget?.id)
        let destination = operation.draft.map { SchedulingDestination.google(connectionID: $0.connectionID, calendarID: $0.calendarID) }
        let calendarName = choices.first { $0.destination == destination }?.name ?? "Google Calendar"
        if operation.kind == .delete {
            receipt = SchedulingReceipt(title: operation.event?.summary ?? operation.draft?.title ?? "Untitled event", span: operation.draft?.scheduling?.span ?? .timed(start: date, end: date.addingTimeInterval(1800), timeZoneID: timeZoneID), calendarName: calendarName, link: nil, conferenceStatus: "Canceled", invitationStatus: "Google accepted the cancellation request. Email delivery is not confirmed.", scope: operation.draft?.scheduling?.scope.label ?? editScope.label, isCanceled: true, eventID: operation.eventID ?? "", recurrenceSummary: "")
            if belongsToEditor || deleteGoogleTarget?.id == operation.eventID {
                googleTarget = nil
                googleInstance = nil
                cancelDeletion()
                markUnmodified()
            }
            if navigate { onRequest?(.saved) }; return
        }
        if belongsToEditor {
            googleTarget = operation.event
            if operation.draft == editorDraft { markUnmodified() }
        }
        let wantMeet = operation.draft?.scheduling?.conference == .googleMeet
        let status = wantMeet ? operation.event?.conferenceState ?? "pending" : operation.draft?.scheduling?.conference == SchedulingConference.none ? "Not requested" : "Existing Meet link"
        let invitationStatus: String
        if operation.kind == .conferenceRepair {
            invitationStatus = operation.priorInvitationRequestAccepted == true ? "An earlier invitation request was accepted. This Meet repair sent no new invitations. Email delivery is not confirmed." : "This Meet repair sent no new invitations. Earlier invitation delivery is not confirmed."
        } else { invitationStatus = operation.invitationRequestAccepted == true ? "Google accepted the send request. Email delivery is not confirmed." : "No invitation-send request was made by this operation." }
        let span = operation.event?.eventSpan(fallbackTimeZoneID: operation.draft?.timeZoneID ?? timeZoneID) ?? operation.draft?.scheduling?.span ?? .timed(start: operation.draft?.start ?? date, end: operation.draft?.end ?? date, timeZoneID: timeZoneID)
        let repeatSummary = operation.event?.recurringEventId != nil ? "Occurrence in a repeating series" : RecurrenceRule.parseGoogle(operation.event?.recurrence ?? [], timeZoneID: operation.draft?.timeZoneID ?? timeZoneID)?.frequency.rawValue.capitalized ?? "Does not repeat"
        receipt = SchedulingReceipt(title: operation.event?.summary ?? title, span: span, calendarName: calendarName, link: operation.meetLink ?? operation.event?.existingMeetLinks.first,
                                    conferenceStatus: status, invitationStatus: invitationStatus, scope: operation.draft?.scheduling?.scope.label ?? editScope.label, isCanceled: false, eventID: operation.eventID ?? "", recurrenceSummary: repeatSummary, localReminder: operation.draft?.scheduling?.localReminder)
        if navigate { onRequest?(wantMeet && operation.meetLink == nil ? .partial : .saved) }
    }
    private func applyRecovery(_ result: GoogleCreationOperation) async throws {
        operation = result
        message = nil
        applyOperation()
        if result.state == .succeeded { local.onGoogleRefresh?() }
        try await persist()
    }
    func checkResult() {
        guard !busy, let service, let operation else { message = "An uncertain Apple Calendar create cannot be retried safely. Inspect Calendar before making a separate event."; return }
        busy = true
        task = Task { [weak self] in guard let self else { return }; defer { busy = false }
            do { try await applyRecovery(service.reconcile(operationID: operation.id)) }
            catch { message = safe(error) }
        }
    }
    func retryCreate() {
        guard !busy, canRetryCreate, let service, let operation else { return }; busy = true
        task = Task { [weak self] in guard let self else { return }; defer { busy = false }
            do { try await applyRecovery(service.retryEvent(operationID: operation.id)) }
            catch { message = safe(error) }
        }
    }
    func repairConference() {
        guard !busy, canRepairConference, let service, let operation, let target = operation.event, let draft = operation.draft else { return }; busy = true
        task = Task { [weak self] in guard let self else { return }; defer { busy = false }
            do { try await applyRecovery(service.repairConference(draft: draft, target: target)) }
            catch { message = safe(error) }
        }
    }
    func edit(_ occurrence: CanonicalOccurrence) {
        guard !restoring else { onRequest?(.today); return }
        guard !outcomeUnknown else { message = "Check the uncertain write before editing another event."; onRequest?(.writeError); return }
        guard !busy else { return }
        if hasSavedDraft {
            if let originalIdentity, originalIdentity == occurrence.writableIdentity, isEditing {
                resumeDraft()
            } else {
                draftReplacement = .edit(occurrence)
                onRequest?(.schedule)
            }
            return
        }
        openEvent(occurrence)
    }
    private func openEvent(_ occurrence: CanonicalOccurrence) {
        guard !busy, let identity = occurrence.writableIdentity else { message = SchedulingError.readOnly.message; return }
        message = nil
        failedToOpenEvent = false
        cancelDeletion()
        busy = true
        task = Task { [weak self] in guard let self else { return }; defer { busy = false }
            do {
                if identity.sourceID.hasPrefix("google/"), let account = providers.connections.first(where: { GoogleCalendarIdentity.sourceID(connectionID: $0.id, calendarID: identity.calendarID) == identity.sourceID }), let service {
                    let event = try await service.loadEvent(connectionID: account.id, calendarID: identity.calendarID, eventID: identity.providerEventID)
                    guard event.organizer?.isSelf == true else { throw SchedulingError.readOnly }
                    try applyGoogle(event, destination: .google(connectionID: account.id, calendarID: identity.calendarID), instance: nil)
                } else {
                    guard nativeCalendarEnabled else { throw SchedulingError.unsupported }
                    let details = try await apple.load(identity: identity)
                    applyApple(details)
                }
                operation = nil; receipt = nil; try await persist()
                onRequest?(supportedScopes.count > 1 ? .series : .editing)
            } catch { reportOpenFailure(error) }
        }
    }
    private func reportOpenFailure(_ error: any Error) {
        failedToOpenEvent = true
        message = safe(error)
        onRequest?(.writeError)
    }
    func selectScope(_ scope: SchedulingEditScope) {
        guard !outcomeUnknown else { onRequest?(.writeError); return }
        guard supportedScopes.contains(scope), !busy else { return }
        message = nil
        guard let original = googleInstance ?? googleTarget, let selected,
              case .google(let id, let calendar) = selected.destination, let service else {
            if isDeleting { deletionScope = scope } else { editScope = scope }
            onRequest?(isDeleting ? .delete : .editing)
            return
        }
        let targetID = scope == .series ? original.recurringEventId ?? original.id : original.id
        busy = true
        task = Task { [weak self] in
            guard let self else { return }
            defer { busy = false }
            do {
                let target = try await service.loadEvent(connectionID: id, calendarID: calendar, eventID: targetID)
                guard target.id == targetID, target.organizer?.isSelf == true else { throw SchedulingError.readOnly }
                if scope == .series {
                    guard target.recurrence?.isEmpty == false else { throw SchedulingError.changed }
                } else {
                    guard target.recurringEventId == original.recurringEventId else { throw SchedulingError.changed }
                }
                if isDeleting {
                    _ = try googleValue(target, destination: selected.destination)
                    deleteGoogleTarget = target
                    deletionScope = scope
                    onRequest?(.delete)
                    return
                }
                try applyGoogle(target, destination: selected.destination, instance: googleInstance)
                try await persist()
                onRequest?(.editing)
            } catch SchedulingError.unsupported where scope == .series {
                unsupportedSeriesID = targetID
                message = "This series uses a repeat rule Morrow can’t edit. Choose this occurrence or manage the series in Google Calendar."
                onRequest?(.series)
            } catch {
                message = safe(error)
                onRequest?(.series)
            }
        }
    }
    func prepareDelete() {
        guard isEditing, !busy, !outcomeUnknown else { return }
        isDeleting = true; deletionScope = editScope; deleteGoogleTarget = googleTarget; deleteAppleTarget = appleTarget
        onRequest?(supportedScopes.count > 1 ? .series : .delete)
    }
    func cancelDeletion() { isDeleting = false; deletionScope = nil; deleteGoogleTarget = nil; deleteAppleTarget = nil }
    func confirmDelete() {
        guard !busy, isEditing, isDeleting, !outcomeUnknown else { return }; busy = true
        task = Task { [weak self] in guard let self else { return }; defer { busy = false }
            do {
                if let googleTarget = deleteGoogleTarget, let service {
                    guard let value = cancellationDraft else { throw SchedulingError.invalidDraft }
                    let cancellation = try GoogleEventDraft.cancellation(of: value, scope: cancellationScope, notifyGuests: true)
                    operation = try await service.deleteScheduledEvent(draft: cancellation, target: googleTarget)
                    applyOperation()
                    try await persist()
                } else if let appleTarget = deleteAppleTarget {
                    guard nativeCalendarEnabled else { throw SchedulingError.unsupported }
                    try await prepareAppleIntent(appleTarget.draft, kind: "delete")
                    try await apple.delete(details: appleTarget, scope: cancellationScope)
                    try await finishAppleIntent(appleTarget)
                    onRequest?(.saved)
                }
                local.requestRefresh(); local.onGoogleRefresh?()
            } catch { await classifyAppleFailure(error); message = safe(error); onRequest?(.writeError) }
        }
    }
    func parseQuickAdd() {
        switch QuickAddParser.parse(quickText, reference: .now, timeZoneID: timeZoneID) {
        case .parsed(let value): chooseQuickAdd(value)
        case .ambiguous(let values): quickCandidates = values; message = "Choose the intended date and time. Nothing has been scheduled."
        case .unsupported(let explanation): message = explanation; quickCandidates = []
        }
    }
    func openFullForm() {
        if title.isEmpty { title = quickText }
        quickText = ""
        quickCandidates = []
        message = nil
        inputsChanged()
        onRequest?(.schedule)
    }
    func chooseQuickAdd(_ value: QuickAddValue) {
        guard !outcomeUnknown else { onRequest?(.writeError); return }
        resetForm(on: nil)
        title = value.title
        timeZoneID = value.timeZoneID
        previousZone = timeZoneID
        form.setTimedRange(start: value.start, end: value.end, explicitEnd: false)
        quickCandidates = []; googleTarget = nil; googleInstance = nil; appleTarget = nil; inputsChanged(); onRequest?(.schedule)
    }
    private func setClock(from instant: Date) {
        clock = ClockTime.display(instant, in: TimeZone(identifier: timeZoneID) ?? .current)
    }
    private func applyGoogle(_ event: GoogleEventRecord, destination: SchedulingDestination, instance: GoogleEventRecord?) throws {
        guard choices.contains(where: { $0.destination == destination }) else { throw SchedulingError.readOnly }
        let value = try googleValue(event, destination: destination)
        guard case .google(let id, let calendarID) = destination,
              let account = providers.connections.first(where: { $0.id == id }),
              let calendar = account.calendars.first(where: { $0.id == calendarID }),
              let occurrence = event.occurrence(connection: account, calendar: calendar) else { throw SchedulingError.invalidDraft }
        googleTarget = event
        googleInstance = event.recurringEventId == nil ? instance : event
        unsupportedSeriesID = nil
        appleTarget = nil
        editScope = value.recurrence == nil ? .occurrence : .series
        originalIdentity = occurrence.identity
        applyDraft(value, reminder: reminderIndex.reminder(for: [occurrence]))
    }

    private func applyApple(_ details: AppleEventDetails) {
        appleTarget = details
        originalIdentity = details.providerIdentity
        googleTarget = nil
        googleInstance = nil
        editScope = .occurrence
        applyDraft(details.draft, reminder: reminderIndex.reminder(for: details))
    }
    private func googleValue(_ event: GoogleEventRecord, destination: SchedulingDestination) throws -> SchedulingDraft {
        guard let start = event.start, let end = event.end else { throw SchedulingError.invalidDraft }
        let calendarZone: String?
        if case .google(let id, let calendarID) = destination {
            calendarZone = providers.connections.first { $0.id == id }?.calendars.first { $0.id == calendarID }?.timeZoneID
        } else { calendarZone = nil }
        let zone = start.timeZone ?? calendarZone ?? timeZoneID
        let span: EventSpan
        if let first = start.day(), let last = end.day() { span = .allDay(start: first, exclusiveEnd: last, timeZoneID: zone) }
        else if let first = start.instant(), let last = end.instant() { span = .timed(start: first, end: last, timeZoneID: zone) }
        else { throw SchedulingError.invalidDraft }
        let recurrence: RecurrenceRule?
        do { recurrence = try event.editableRecurrence(calendarZone: zone) }
        catch { throw SchedulingError.unsupported }
        let conference: SchedulingConference = event.meetLink != nil ? .googleMeet : event.existingMeetLinks.first.map { .existing($0) } ?? .none
        return SchedulingDraft(destination: destination, title: event.summary ?? "", span: span, location: event.location ?? "", notes: event.description ?? "", guests: (event.attendees ?? []).compactMap(\.email), conference: conference, recurrence: recurrence)
    }
    private func applyDraft(_ value: SchedulingDraft, reminder: EventReminder?) {
        form = SchedulingForm()
        quickCandidates = []
        if let choice = choices.first(where: { $0.destination == value.destination }) { destinationID = choice.id }
        operation = nil
        receipt = nil
        cancelDeletion()
        title = value.title
        form.loadSpan(value.span)
        form.loadReminder(reminder)
        location = value.location; notes = value.notes; guestText = value.guests.joined(separator: ", "); invitationsConfirmed = false
        includeMeet = value.conference == .googleMeet
        if case .existing(let link) = value.conference { existingLink = link.value } else { existingLink = "" }
        repeatFrequency = value.recurrence?.frequency.rawValue ?? "none"; repeatInterval = value.recurrence?.interval ?? 1; repeatWeekdays = Set(value.recurrence?.weekdays ?? [])
        if let recurrence = value.recurrence {
            switch recurrence.end { case .count(let count): repeatByDate = false; repeatCount = count
            case .until(let day): repeatByDate = true; repeatUntil = day.date(in: TimeZone(identifier: timeZoneID) ?? .current) ?? date }
        }
        previousZone = timeZoneID
        draftReplacement = nil
        markUnmodified()
    }
    private func completeAppleSave(_ value: AppleEventDetails, intent: AppleSchedulingIntent) {
        let canceled = intent.kind == "delete"
        receipt = SchedulingReceipt(title: value.draft.title, span: value.draft.span, calendarName: selected?.name ?? "Apple Calendar", link: value.occurrence.links.first,
                                    conferenceStatus: "Existing link or no conference", invitationStatus: "Apple Calendar invitations are managed in Calendar.", scope: cancellationScope.label,
                                    isCanceled: canceled, eventID: value.nativeCalendarItemIdentifier ?? value.occurrence.identity.providerEventID,
                                    recurrenceSummary: value.draft.recurrence?.frequency.rawValue ?? "Does not repeat", localReminder: intent.draft.localReminder)
        appleTarget = canceled ? nil : value
        originalIdentity = appleTarget?.providerIdentity
        cancelDeletion()
        markUnmodified()
    }
    func reopenSaved() {
        guard !outcomeUnknown else { message = "Check the uncertain write before reopening an event."; onRequest?(.writeError); return }
        guard !busy, receipt?.isCanceled != true else { return }; busy = true
        failedToOpenEvent = false
        message = nil
        task = Task { [weak self] in guard let self else { return }; defer { busy = false }
            do {
                if let completed = operation, completed.eventID == receipt?.eventID,
                   let target = completed.event, let context = completed.draft,
                   let service {
                    let id = context.connectionID, calendar = context.calendarID
                    guard choices.contains(where: { $0.destination == .google(connectionID: id, calendarID: calendar) }) else { throw SchedulingError.readOnly }
                    let fresh = try await service.loadEvent(connectionID: id, calendarID: calendar, eventID: target.id)
                    try applyGoogle(fresh, destination: .google(connectionID: id, calendarID: calendar), instance: nil)
                } else if let target = googleTarget, let selected, case .google(let id, let calendar) = selected.destination, let service {
                    let fresh = try await service.loadEvent(connectionID: id, calendarID: calendar, eventID: target.id)
                    try applyGoogle(fresh, destination: selected.destination, instance: nil)
                } else if let target = appleTarget {
                    guard nativeCalendarEnabled else { throw SchedulingError.unsupported }
                    let fresh = try await apple.load(details: target)
                    applyApple(fresh)
                }
                else { throw SchedulingError.notFound }
                try await persist(); onRequest?(supportedScopes.count > 1 ? .series : .editing)
            } catch { reportOpenFailure(error) }
        }
    }
    private func prepareAppleIntent(_ draft: SchedulingDraft, kind: String) async throws {
        guard applePendingOperationID == nil else { throw ProviderError.unknownOutcome }
        let intent = AppleSchedulingIntent(id: UUID().uuidString, kind: kind, state: .sending, draft: draft, original: appleTarget, result: nil, createdAt: .now)
        appleOperation = intent
        try await saveAppleIntent(intent)
        applePendingOperationID = intent.id; try await persist()
    }
    private func finishAppleIntent(_ result: AppleEventDetails) async throws {
        guard var intent = appleOperation else { throw SchedulingError.storage }
        intent.result = result; intent.state = .succeeded
        try await saveAppleIntent(intent)
        reminderIndex.apply(intent)
        onRemindersChanged?()
        appleOperation = intent
        applePendingOperationID = nil
        completeAppleSave(result, intent: intent)
        try await persist()
        if intent.kind == "edit" { await onAppleIdentityChange?(result, intent.original) }
    }
    private func saveAppleIntent(_ intent: AppleSchedulingIntent) async throws {
        guard let store = local.store else { throw SchedulingError.storage }
        try await store.saveAppleSchedulingOperation(id: intent.id, payload: JSONEncoder().encode(intent))
    }
    private func classifyAppleFailure(_ error: any Error) async {
        guard applePendingOperationID != nil, var intent = appleOperation, intent.state != .succeeded else { return }
        if let error = error as? SchedulingError, [.invalidDraft, .invalidRecurrence, .invalidTime, .unsupported, .readOnly, .changed, .permission, .notFound].contains(error) {
            intent.state = .rejected; applePendingOperationID = nil
        } else { intent.state = .unknown }
        appleOperation = intent; try? await saveAppleIntent(intent); try? await persist()
    }
    func acknowledgeAppleUnknown() {
        guard acknowledgeAppleResult, !busy, var intent = appleOperation, applePendingOperationID != nil else { return }
        busy = true
        task = Task { [weak self] in guard let self else { return }; defer { busy = false }
            do {
                intent.state = .acknowledged; try await saveAppleIntent(intent)
                appleOperation = intent; applePendingOperationID = nil; acknowledgeAppleResult = false
                resetForm(on: nil); try await persist(); onRequest?(.schedule)
            } catch { message = SchedulingError.storage.message }
        }
    }
    private func safe(_ error: any Error) -> String { (error as? SchedulingError)?.message ?? (error as? ProviderError)?.message ?? "The change could not be confirmed. Your draft is kept; check the result before retrying." }
    func openProvider() {
        if let raw = googleTarget?.htmlLink, let url = URL(string: raw), url.scheme == "https", ["www.google.com", "calendar.google.com"].contains(url.host) { NSWorkspace.shared.open(url) }
        else if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.iCal") { NSWorkspace.shared.open(url) }
    }
}
