import Foundation
import Observation
import AppKit
import MorrowCore

@Observable
@MainActor
final class LocalWorkspace {
    private(set) var state = LocalState()
    private(set) var permission: CalendarPermission = .notDetermined
    private(set) var isLoading = true
    private(set) var isRefreshing = false
    private(set) var isRequestingPermission = false
    private(set) var dataError: LocalDataError?
    private(set) var actionError: String?
    private(set) var loadedWindows: [LoadedWindow] = []
    private var selectedIdentity: OccurrenceIdentity?
    var selectedOccurrence: CanonicalOccurrence? {
        get { selectedIdentity.flatMap { projection.occurrence(containing: $0) } }
        set { selectedIdentity = newValue?.primary.identity }
    }
    var editingRoomID: String?
    var roomName = "" { didSet { queueDraftSave() } }
    var roomURL = "" { didSet { queueDraftSave() } }
    var roomHost = "" { didSet { queueDraftSave() } }
    var roomToDelete: SavedRoom?
    var localLinkDraft = ""
    let directory: URL
    @ObservationIgnored var onChange: (() -> Void)?
    private(set) var store: LocalStore?
    @ObservationIgnored private let source: any CalendarSource
    @ObservationIgnored private var refreshTask: Task<Void, Never>?
    @ObservationIgnored private var accessTask: Task<Void, Never>?
    @ObservationIgnored private var serial: UInt64 = 0
    private var stateSerial: UInt64 = 0
    @ObservationIgnored private var draftTask: Task<Void, Never>?
    private(set) var lastRefreshCompleted: Date?
    private var browsedMonth: CalendarMonth

    init(directory: URL, source: any CalendarSource = EventKitCalendarSource()) {
        self.directory = directory; self.source = source
        let parts = Calendar.current.dateComponents([.year, .month], from: .now)
        browsedMonth = CalendarMonth(year: parts.year ?? 2026, month: parts.month ?? 1)
    }

    var googleConnections: [ProviderConnection] = []
    var associations: [GoogleCalendarAssociation] = []
    var onGoogleSelection: ((String, String, Bool) -> Void)?
    var onGoogleRefresh: (() -> Void)?
    var currentMonth: CalendarMonth { browsedMonth }
    var readableState: LocalState { GoogleAgenda.visibleState(state, applePermission: permission.canRead, connections: googleConnections, associations: associations) }
    var calendars: [SourceCalendar] { readableState.snapshots.flatMap(\.calendars) }
    var canReadAgenda: Bool { permission.canRead || googleConnections.contains(where: { $0.isActive && GoogleScopes.permitsRead($0.scopes) }) }
    var projection: AgendaProjection { AgendaProjection(state: readableState) }
    var nextCall: CanonicalOccurrence? { projection.nextCall(now: .now) }
    var syncSummary: CalendarSyncSummary { CalendarSyncSummary(visible: readableState, now: .now) }
    var hasStaleSources: Bool { !syncSummary.isEmpty }

    func start() async {
        isLoading = true
        do {
            let opened = try await LocalStore.open(directory: directory)
            state = try await opened.state()
            if let draft = try await opened.roomDraft() {
                editingRoomID = draft.localID; roomName = draft.name; roomURL = draft.url; roomHost = draft.hostLabel
            }
            store = opened
            dataError = nil
            permission = await source.authorization()
            isLoading = false
            if permission.canRead { requestRefresh() }
        } catch { failedToOpen(error); return }
        onChange?()
    }

    func failedToOpen(_ error: any Error) {
        stop()
        serial &+= 1
        store = nil
        isLoading = false
        isRefreshing = false
        dataError = (error as? LocalDataError) ?? (error is DecodingError ? .corruptPayload : .storageUnavailable)
        onChange?()
    }

    func requestRefresh() {
        refreshTask?.cancel(); serial &+= 1
        let requested = serial
        refreshTask = Task { [weak self] in
            guard let self, let store else { return }
            isRefreshing = true
            defer { if requested == serial { isRefreshing = false; onChange?() } }
            permission = await source.authorization()
            guard permission.canRead else { return }
            let windows = LoadedWindow.windows(now: .now, month: browsedMonth)
            do {
                _ = try await LocalRefreshService(store: store, source: source).refresh(windows: windows, now: .now)
                guard requested == serial, !Task.isCancelled else { return }
                await reloadState(); loadedWindows = windows; dataError = nil; lastRefreshCompleted = .now
            } catch is CancellationError { return }
            catch {
                guard requested == serial else { return }
                if (error as? LocalDataError) == .calendarPermission { permission = await source.authorization() }
                else { dataError = (error as? LocalDataError) ?? .calendarReadFailed }
            }
        }
    }

    func reloadState() async {
        guard let store else { return }
        stateSerial &+= 1; let requested = stateSerial
        do {
            let updated = try await store.state()
            guard requested == stateSerial else { return }
            state = updated; onChange?()
        } catch { actionError = LocalDataError.storageUnavailable.safeDescription }
    }

    func browse(_ month: CalendarMonth) { browsedMonth = month; requestRefresh(); onGoogleRefresh?() }

    func requestAccess(completion: @escaping @MainActor () -> Void) {
        guard !isRequestingPermission else { return }
        accessTask = Task { [weak self] in
            guard let self else { return }
            isRequestingPermission = true
            defer { isRequestingPermission = false; onChange?() }
            do { permission = try await source.requestAccess() }
            catch { actionError = "Calendar access could not be requested. Check Privacy & Security → Calendars in System Settings." }
            if permission.canRead { requestRefresh() }
            completion()
        }
    }

    func setSelected(_ calendar: SourceCalendar, value: Bool) {
        if let connectionID = GoogleCalendarIdentity.connectionID(sourceID: calendar.sourceID) {
            onGoogleSelection?(connectionID, calendar.id, value); return
        }
        perform { store in
            try await store.setSelected(sourceID: calendar.sourceID, calendarID: calendar.id, selected: value)
            self.requestRefresh()
        }
    }

    func editRoom(_ room: SavedRoom?) {
        if let room {
            editingRoomID = room.id; roomName = room.name; roomURL = room.link.value; roomHost = room.hostLabel
        } else if editingRoomID != nil {
            editingRoomID = nil; roomName = ""; roomURL = ""; roomHost = ""
        }
        actionError = nil
    }

    func saveRoom(completion: @escaping @MainActor () -> Void) {
        do {
            let value = try SavedRoom(id: editingRoomID ?? UUID().uuidString, name: roomName, link: MeetingURL(roomURL), hostLabel: roomHost)
            perform({ store in try await store.saveRoom(value) }, completion: completion)
        } catch { actionError = (error as? LocalDataError)?.safeDescription ?? "The bookmark could not be saved." }
    }

    func deleteRoom(_ room: SavedRoom) { perform { try await $0.deleteRoom(id: room.id) } }
    func hide(_ event: CanonicalOccurrence) { perform { try await $0.setHidden(event.records.map(\.id), hidden: true, now: .now) } }
    func restore(_ id: String) { perform { try await $0.setHidden([id], hidden: false, now: .now) } }
    func saveLocalLink(completion: @escaping @MainActor () -> Void) {
        guard let event = selectedOccurrence else { return }
        do {
            let link = try MeetingURL(localLinkDraft)
            perform({ try await $0.setLocalLink(link, occurrenceID: event.primary.id) }, completion: completion)
        } catch { actionError = LocalDataError.invalidURL.safeDescription }
    }

    func removeLocalLink() {
        guard let selectedOccurrence else { return }
        perform { store in for record in selectedOccurrence.records { try await store.removeLocalLink(occurrenceID: record.id) } }
    }

    func copy(_ link: MeetingURL) {
        NSPasteboard.general.clearContents(); NSPasteboard.general.setString(link.value, forType: .string)
    }
    func showPrivacySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Calendars") { NSWorkspace.shared.open(url) }
    }
    func revealData() { NSWorkspace.shared.activateFileViewerSelecting([directory]) }
    func stop() { refreshTask?.cancel(); accessTask?.cancel(); draftTask?.cancel() }

    private var roomDraft: RoomDraft {
        var draft = RoomDraft(); draft.localID = editingRoomID; draft.name = roomName; draft.url = roomURL; draft.hostLabel = roomHost
        return draft
    }
    private func queueDraftSave() {
        guard let store else { return }
        draftTask?.cancel()
        let draft = roomDraft
        draftTask = Task { [weak self] in
            do { try await Task.sleep(for: .milliseconds(250)); try await store.saveRoomDraft(draft) }
            catch is CancellationError {}
            catch { self?.actionError = LocalDataError.storageUnavailable.safeDescription }
        }
    }
    func flushDraft() async throws { draftTask?.cancel(); if let store { try await store.saveRoomDraft(roomDraft) } }


    var redactedDiagnostics: String {
        RedactedDiagnostics.report(state: readableState, permission: permission,
                                   version: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "development",
                                   storageAvailable: store != nil)
    }

    func refreshAndWait() async {
        requestRefresh()
        await waitForCurrentRefresh()
    }

    func waitForCurrentRefresh() async {
        await refreshTask?.value
    }

    private func perform(_ operation: @escaping @MainActor (LocalStore) async throws -> Void, completion: @escaping @MainActor () -> Void = {}) {
        Task { [weak self] in
            guard let self else { return }
            guard let store else { actionError = LocalDataError.storageUnavailable.safeDescription; return }
            do { try await operation(store); await reloadState(); actionError = nil; completion() }
            catch { actionError = (error as? LocalDataError)?.safeDescription ?? LocalDataError.storageUnavailable.safeDescription }
        }
    }
}
