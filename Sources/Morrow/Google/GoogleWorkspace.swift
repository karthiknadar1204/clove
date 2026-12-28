import Foundation
import Observation
import MorrowCore

/// Native presentation for account-bound Google sync and compact creation flows.
@Observable
@MainActor
final class GoogleWorkspace {
    var selectedConnectionID = ""
    var calendarID = ""
    var title = ""
    var startDate = Date().addingTimeInterval(3600)
    var endDate = Date().addingTimeInterval(5400)
    var timeZoneID = TimeZone.current.identifier
    var guestText = ""
    var invitationsConfirmed = false
    var eventMode = false
    var reviewing = false
    var acknowledgeUnknown = false
    private(set) var busy = false
    private(set) var syncing = false
    private(set) var message: String?
    private(set) var operation: GoogleCreationOperation?
    private(set) var operations: [GoogleCreationOperation] = []
    var editing: GoogleCreationOperation?
    private(set) var savedDraft: GoogleEventDraft?
    private let providers: ProviderWorkspace
    private let local: LocalWorkspace
    private let configuredClient: (any GoogleWorkspaceClient)?
    private var service: GoogleWorkspaceService?
    private var task: Task<Void, Never>?
    private var refreshPending = false
    private var lastSyncAttempt: Date?
    private var syncTask: Task<Void, Never>?
    var onRequest: ((ScreenID) -> Void)?
    var onChange: (() -> Void)?
    init(providers: ProviderWorkspace, local: LocalWorkspace, client: (any GoogleWorkspaceClient)? = nil) { self.providers = providers; self.local = local; configuredClient = client }
    var accounts: [ProviderConnection] { providers.connections.filter(\.isActive) }
    var selected: ProviderConnection? { providers.connections.first { $0.id == selectedConnectionID && (eventMode || $0.isActive) } }
    var ownedCalendars: [ProviderCalendar] { selected?.calendars.filter { $0.accessRole == "owner" && $0.supportsMeet == true } ?? [] }
    var canCreateMeet: Bool { selected?.scopes.contains(GoogleScopes.meetCreation) == true }
    var canWrite: Bool { selected?.scopes.contains(GoogleScopes.ownedEvents) == true }

    func start(restoring draft: GoogleEventDraft?, operations: [GoogleCreationOperation]) async {
        guard let store = local.store else { return }
        let client: any GoogleWorkspaceClient
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--google-test-backend") { client = DevelopmentGoogleWorkspaceClient() }
        else { client = GoogleWorkspaceAPI() }
        #else
        client = GoogleWorkspaceAPI()
        #endif
        service = providers.makeGoogleService(store: store, client: configuredClient ?? client)
        if let draft, draft.scheduling == nil {
            savedDraft = draft
            selectedConnectionID = draft.connectionID; calendarID = draft.calendarID; title = draft.title
            startDate = draft.start; endDate = draft.end; timeZoneID = draft.timeZoneID; guestText = draft.guests.joined(separator: ", ")
        }
        self.operations = operations
        operation = unresolvedCreation
        connectionsChanged()
        await refreshAndWait()
    }
    func connectionsChanged() {
        local.googleConnections = providers.connections
        if !eventMode { selectAvailableHost() }
        else { chooseCalendar() }
        Task { [weak self] in
            guard let self else { return }
            local.associations = (try? await local.store?.googleAssociations()) ?? []
            await local.reloadState()
        }
        onChange?()
    }
    private func selectAvailableHost() {
        if !accounts.contains(where: { $0.id == selectedConnectionID }) { selectedConnectionID = accounts.first?.id ?? "" }
        chooseCalendar()
    }
    func chooseCalendar() {
        guard selected?.requiresReauthorization != true else { return }
        if !ownedCalendars.contains(where: { $0.id == calendarID }) { calendarID = ownedCalendars.first?.id ?? "" }
    }
    func requestRefresh(force: Bool = false) {
        if syncing { refreshPending = refreshPending || force; return }
        guard !syncing, service != nil, (force || (lastSyncAttempt.map({ Date().timeIntervalSince($0) >= 60 }) ?? true)) else { return }
        syncTask = Task { [weak self] in await self?.refreshAndWait() }
    }
    func refreshAndWait() async {
        guard !syncing, let service else { return }
        syncing = true; lastSyncAttempt = .now
        defer {
            syncing = false; onChange?()
            if refreshPending { refreshPending = false; requestRefresh(force: true) }
        }
        for account in accounts {
            do { try await service.sync(connectionID: account.id, windows: LoadedWindow.windows(now: .now, month: local.currentMonth)) }
            catch { message = (error as? ProviderError ?? .offline).message }
        }
        try? await providers.reloadPresentation()
        local.googleConnections = providers.connections
        chooseCalendar()
        await local.reloadState()
    }
    private var unresolvedCreation: GoogleCreationOperation? {
        operations.first { $0.draft?.scheduling == nil && [.sending, .unknown].contains($0.state) }
    }

    func begin(event: Bool = false) {
        if eventMode { stashDraft() }
        eventMode = event; reviewing = false; editing = nil; message = nil
        if !eventMode { selectAvailableHost() }
        if let pending = unresolvedCreation {
            operation = pending
            onRequest?(.creationError)
        }
        else { operation = nil; onRequest?(.instant) }
    }
    func requestCapability(_ capability: GoogleCapability) {
        guard let selected else { onRequest?(.providerPicker); return }
        guard providers.prepareAuthorization(for: selected, capability: capability, from: .instant) else { return }
        onRequest?(.reconnect)
    }
    var draft: GoogleEventDraft {
        GoogleEventDraft(connectionID: selectedConnectionID, calendarID: calendarID, title: title, start: startDate, end: endDate, timeZoneID: timeZoneID, guests: guestText.split(separator: ",").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }, invitationsConfirmed: invitationsConfirmed, editingOperationID: editing?.id)
    }
    func review() {
        do { _ = try draft.validated(); reviewing = true; message = nil; Task { try? await local.store?.saveGoogleDraft(draft) } }
        catch { message = ProviderError.invalidEvent.message }
    }
    func create() {
        guard !busy, let service, selected?.requiresReauthorization == false else { return }
        busy = true; message = nil
        let chosen = selectedConnectionID; let draft = draft; let eventMode = eventMode; let editing = editing
        onRequest?(.generating)
        task = Task { [self] in
            defer { busy = false }
            do {
                operation = try await (eventMode ? service.createEvent(draft: draft, editing: editing) : service.createMeet(connectionID: chosen))
                operations = try await service.operations()
                if let operation, operation.state == .succeeded, var draft = operation.draft {
                    draft.editingOperationID = operation.id; savedDraft = draft; self.editing = operation
                    try? await local.store?.saveGoogleDraft(draft)
                }
                onRequest?(operation?.state == .succeeded ? .created : .creationError)
                requestRefresh()
            } catch { message = (error as? ProviderError ?? .storage).message; onRequest?(.creationError) }
        }
    }
    func checkResult(retry: Bool = false) {
        guard !busy, let service, let operation else { return }
        busy = true; message = nil
        task = Task { [self] in
            defer { busy = false }
            do {
                self.operation = try await (retry ? service.retryEvent(operationID: operation.id) : service.reconcile(operationID: operation.id))
                let retained = try await local.store?.googleDraft()
                savedDraft = retained?.scheduling == nil ? retained : nil
                operations = try await service.operations(); onRequest?(self.operation?.state == .succeeded ? .created : .creationError); requestRefresh()
            } catch { message = (error as? ProviderError ?? .storage).message }
        }
    }
    func beginEdit() {
        guard let operation else { return }
        if operation.state == .succeeded { openEditor(operation) }
        else if operation.kind == .edit, operation.state == .failed,
                let base = operations.first(where: { $0.state == .succeeded && $0.connectionID == operation.connectionID && $0.eventID == operation.eventID }) {
            openEditor(base, preserving: operation.draft)
        }
    }
    private func openEditor(_ original: GoogleCreationOperation, preserving draft: GoogleEventDraft? = nil) {
        guard !busy, let service else { return }
        busy = true; message = nil
        task = Task { [self] in
            defer { busy = false }
            do {
                let refreshed = try await service.reconcile(operationID: original.id)
                guard let event = refreshed.event, var value = draft ?? refreshed.draft,
                      let start = event.start?.instant(), let end = event.end?.instant(),
                      event.recurringEventId == nil, event.recurrence?.isEmpty != false else { throw ProviderError.unsupported }
                if draft == nil {
                    value.title = event.summary ?? ""
                    value.start = start; value.end = end
                    value.timeZoneID = event.start?.timeZone ?? value.timeZoneID
                }
                value.guests = []; value.invitationsConfirmed = false; value.editingOperationID = refreshed.id
                operation = refreshed; operations = try await service.operations(); editing = refreshed
                applyDraft(value); onRequest?(.instant)
            } catch { message = (error as? ProviderError ?? .storage).message }
        }
    }
    func startSeparateAction() {
        guard acknowledgeUnknown, !busy, let service, let operation else { return }
        busy = true
        task = Task { [self] in
            defer { busy = false }
            do {
                try await service.acknowledgeSeparateAction(operationID: operation.id)
                operations = try await service.operations(); self.operation = nil; acknowledgeUnknown = false; onRequest?(.instant)
            } catch { message = (error as? ProviderError ?? .storage).message }
        }
    }
    func saveAsRoom() {
        guard let link = operation?.meetLink else { return }
        local.editRoom(nil); local.roomName = operation?.draft?.title ?? "My Google Meet"; local.roomURL = link.value; local.roomHost = providers.connections.first { $0.id == operation?.connectionID }?.email ?? ""
        onRequest?(.roomEditor)
    }
    func startNewCalendar() {
        if eventMode { stashDraft() }
        editing = nil; title = ""; guestText = ""; invitationsConfirmed = false
        startDate = Date().addingTimeInterval(3600); endDate = startDate.addingTimeInterval(1800)
        eventMode = true; reviewing = false
    }
    func continueDraft() {
        guard let draft = savedDraft else { return }
        if let id = draft.editingOperationID {
            guard let original = operations.first(where: { $0.id == id && $0.state == .succeeded }) else { message = ProviderError.stale.message; return }
            openEditor(original, preserving: draft); return
        }
        editing = nil; applyDraft(draft)
    }
    private func applyDraft(_ draft: GoogleEventDraft) {
        selectedConnectionID = draft.connectionID; calendarID = draft.calendarID; title = draft.title
        startDate = draft.start; endDate = draft.end; timeZoneID = draft.timeZoneID
        guestText = draft.guests.joined(separator: ", "); invitationsConfirmed = false; eventMode = true; reviewing = false
    }
    func stashDraft() {
        let captured = draft; savedDraft = captured
        Task { [weak self] in try? await self?.local.store?.saveGoogleDraft(captured) }
    }
    func returnToInstant() {
        if eventMode { stashDraft() }
        eventMode = false; reviewing = false; editing = nil
        selectAvailableHost()
    }
    func finishPendingOperation() async { await task?.value }
    func flushDraft() async throws { if eventMode { let value = draft; savedDraft = value; try await local.store?.saveGoogleDraft(value) } }
}
