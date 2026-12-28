import Foundation
import Observation
import MorrowCore

@Observable
@MainActor
final class ShellSession {
    let updates = UpdateController()
    var model = ShellModel() {
        didSet { if model.meetingDraft != oldValue.meetingDraft { queueMeetingDraftSave() } }
    }
    @ObservationIgnored private var draftTask: Task<Void, Never>?
    @ObservationIgnored private var startup: Task<Void, Never>?
    var appearance: AppAppearance = .system {
        didSet { onAppearanceChange?(appearance); if !isDevelopment { preferences.set(appearance.rawValue, forKey: "appearance") } }
    }
    var month = CalendarMonth(year: 2026, month: 11)
    var selectedDay = 18
    var search = ""
    private(set) var eventOrigin: EventOrigin = .meetings
    var provider: ProviderKind = .google
    var textScale = 1.0 { didSet { if !isDevelopment { preferences.set(textScale, forKey: "textScale") } } }
    var privateTitles = false { didSet { if !isDevelopment { preferences.set(privateTitles, forKey: "privateTitles") }; attention?.privacyChanged(); onStatusChange?() } }
    var localCallLink = ""
    var reminderTitle = ""
    var reminderList = "Work"
    var reminderDate = Date()
    var licenseInput = ""
    let picker = PickerPresentation()
    var showNotice = false
    var notice = ""
    let isDevelopment: Bool
    let isControlledTest: Bool
    var hasCompletedOnboarding = false { didSet { if !isDevelopment { preferences.set(hasCompletedOnboarding, forKey: "onboarded") } } }
    var meetings: MeetingWorkspace?
    var shortcuts: GlobalShortcuts?
    var google: GoogleWorkspace?
    var scheduling: SchedulingWorkspace?
    var reminders: RemindersWorkspace?
    var providers: ProviderWorkspace?
    var license: LicenseWorkspace?
    var local: LocalWorkspace?
    var attention: AttentionWorkspace?
    @ObservationIgnored private let preferences: UserDefaults
    @ObservationIgnored var onStatusChange: (() -> Void)?
    var rooms: [RoomItem] = []
    var agendaState: ContentState<[AgendaItem]> = .loading
    @ObservationIgnored var onRequest: ((ScreenID) -> Void)?
    @ObservationIgnored var onSettingsRequest: ((ScreenID) -> Void)?
    @ObservationIgnored var onContentHeight: ((ScreenID, CGFloat) -> Void)?
    @ObservationIgnored var onClose: (() -> Void)?
    @ObservationIgnored var onPinChange: (() -> Void)?
    @ObservationIgnored var onAppearanceChange: ((AppAppearance) -> Void)?

    init(preview: Bool = false, directory: URL? = nil, preferences: UserDefaults = .standard, source: (any CalendarSource)? = nil, controlledTest: Bool = false, providerControlledTest: Bool = false, notificationClient: (any MeetingNotificationClient)? = nil, loginClient: (any LoginItemClient)? = nil) {
        self.preferences = preferences
        isControlledTest = controlledTest
        #if DEBUG
        isDevelopment = preview
        if preview {
            rooms = DevelopmentFixtures.rooms
            model.meetingDraft = DevelopmentFixtures.meetingDraft
            agendaState = .ready(DevelopmentFixtures.events)
            return
        }
        #else
        isDevelopment = false
        #endif
        license = LicenseWorkspace()
        license?.onRequest = { [weak self] screen in self?.request(screen) }
        license?.onChange = { [weak self] in
            guard let self else { return }
            self.model.screen = self.allowedScreen(self.model.screen)
            self.attention?.inputsChanged()
            self.onStatusChange?()
        }
        appearance = AppAppearance(rawValue: preferences.string(forKey: "appearance") ?? "") ?? .system
        privateTitles = preferences.bool(forKey: "privateTitles")
        let scale = preferences.double(forKey: "textScale")
        textScale = (1...1.8).contains(scale) ? scale : 1
        hasCompletedOnboarding = preferences.bool(forKey: "onboarded")
        model.popoverPolicy.isPinned = preferences.bool(forKey: "keepAgendaPinned")
        let parts = Calendar.current.dateComponents([.year, .month, .day], from: .now)
        month = CalendarMonth(year: parts.year ?? 2026, month: parts.month ?? 1)
        selectedDay = parts.day ?? 1
        agendaState = .empty
        #if DEBUG
        let dataFolder = "Clove/Morrow"
        #else
        let dataFolder = "Morrow"
        #endif
        let location = directory ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent(dataFolder, isDirectory: true)
        local = LocalWorkspace(directory: location, source: source ?? EventKitCalendarSource())
        meetings = MeetingWorkspace(controlled: controlledTest)
        meetings?.onSaved = { [weak self] in Task { await self?.local?.reloadState() } }
        meetings?.onRequest = { [weak self] screen in self?.request(screen) }
        meetings?.onOpened = { [weak self] id in self?.attention?.manualOpened(occurrenceID: id) }
        meetings?.beforeOpen = { [weak self] id in
            guard let self, self.license?.canUseApp == true else { return false }
            let saved = await self.attention?.prepareManualOpen(occurrenceID: id) ?? true
            return saved && self.license?.canUseApp == true
        }
        shortcuts = GlobalShortcuts(preferences: preferences)
        shortcuts?.onConflict = { [weak self] in self?.request(.shortcutConflict) }
        providers = ProviderWorkspace(directory: location, controlledTest: providerControlledTest)
        if let providers, let local {
            #if DEBUG
            let googleClient: any GoogleWorkspaceClient = ProcessInfo.processInfo.arguments.contains("--google-test-backend") ? DevelopmentGoogleWorkspaceClient(directory: location) : GoogleWorkspaceAPI()
            #else
            let googleClient: any GoogleWorkspaceClient = GoogleWorkspaceAPI()
            #endif
            scheduling = SchedulingWorkspace(local: local, providers: providers, client: googleClient, nativeCalendarEnabled: !controlledTest)
            scheduling?.onRequest = { [weak self] in self?.request($0) }
            scheduling?.onRemindersChanged = { [weak self] in self?.attention?.inputsChanged() }
            scheduling?.onAppleIdentityChange = { [weak self] result, original in await self?.attention?.rememberAppleIdentity(result, original: original) }
            reminders = RemindersWorkspace(controlled: controlledTest)
            google = GoogleWorkspace(providers: providers, local: local, client: googleClient)
            google?.onRequest = { [weak self] screen in
                guard let self else { return }
                self.request(screen == .instant && self.scheduling?.googleOutcomeUnknown == true ? .writeError : screen)
            }
            google?.onChange = { [weak self] in self?.attention?.inputsChanged(); self?.onStatusChange?() }
            providers.onConnectionsChange = { [weak self] in
                self?.google?.connectionsChanged(); self?.google?.requestRefresh(force: true)
            }
            local.onGoogleSelection = { [weak providers] id, calendar, value in providers?.select(calendar, connectionID: id, selected: value) }
            local.onGoogleRefresh = { [weak self] in self?.google?.requestRefresh(force: true) }
        }
        providers?.onReturn = { [weak self] connection in
            guard let self, let providers = self.providers else { return }
            guard let connection else { self.request(.auth); return }
            self.hasCompletedOnboarding = true
            if providers.authorizationOrigin == .schedule {
                await self.scheduling?.resumeAfterGrant(connectionID: connection.id)
            } else if connection.scopes.contains(GoogleScopes.ownedEvents) {
                await self.scheduling?.reloadChoices()
            }
            guard !Task.isCancelled else { return }
            self.returnFromGoogleAuthorization()
        }
        local?.onChange = { [weak self] in self?.attention?.inputsChanged(); self?.onStatusChange?() }
        attention = AttentionWorkspace(session: self, defaults: preferences, notifications: notificationClient ?? NativeMeetingNotificationClient(), login: loginClient ?? NativeLoginItemClient())
    }

    func requestGoogleAccess(_ capability: GoogleCapability, for account: ProviderConnection,
                             from origin: ProviderWorkspace.AuthorizationOrigin) {
        guard providers?.prepareAuthorization(for: account, capability: capability, from: origin) == true else { return }
        request(.reconnect)
    }

    func returnFromGoogleAuthorization() {
        switch providers?.authorizationOrigin {
        case .schedule: request(scheduling?.isEditing == true ? .editing : .schedule)
        case .instant: request(.instant)
        case .settings:
            if model.screen == .auth || model.screen == .reconnect { model.screen = allowedScreen(.today) }
            requestSettings(.accounts)
        case .accounts, nil: request(.accounts)
        }
    }

    private func queueMeetingDraftSave() {
        guard startup == nil, let store = local?.store else { return }
        draftTask?.cancel(); let draft = model.meetingDraft
        draftTask = Task { [weak self] in
            do { try await Task.sleep(for: .milliseconds(250)); try await store.saveMeetingDraft(draft) }
            catch is CancellationError {}
            catch { self?.notice = LocalDataError.storageUnavailable.safeDescription; self?.showNotice = true }
        }
    }
    func flushDrafts() async -> Bool {
        await startup?.value
        guard let store = local?.store else { return true }
        draftTask?.cancel()
        await meetings?.flushPendingPreferences()
        do {
            try await store.saveMeetingDraft(model.meetingDraft)
            try await local?.flushDraft()
            try await google?.flushDraft()
            try await scheduling?.flush()
            try await reminders?.flushDraft()
            guard await attention?.flush() ?? true else { throw LocalDataError.storageUnavailable }
            return true
        } catch { notice = LocalDataError.storageUnavailable.safeDescription; showNotice = true; return false }
    }

    var selectedDate: LocalDay {
        LocalDay(containing: Calendar.current.date(from: DateComponents(year: month.year, month: month.month, day: selectedDay)) ?? .now, in: .current)
    }

    func startLocalWorkspace() async {
        if let startup { return await startup.value }
        guard local?.store == nil else { return }
        let task = Task { await openWorkspace() }
        startup = task
        await task.value
        startup = nil
    }

    private func openWorkspace() async {
        await license?.start()
        guard let local else { return }
        await local.start()
        guard let store = local.store else { return }
        let savedSchedule: SchedulingWorkspace.Recovery
        let savedConnections: [ProviderConnection]
        let googleDraft: GoogleEventDraft?
        do {
            let meeting = try await store.meetingDraft()
            savedConnections = try await store.providerConnections()
            googleDraft = try await store.googleDraft()
            savedSchedule = try await SchedulingWorkspace.Recovery(from: store)
            try await reminders?.restoreDraft(from: store)
            if let meeting { model.meetingDraft = meeting }
        } catch {
            local.failedToOpen(error)
            return
        }
        providers?.restore(savedConnections, from: store)
        await scheduling?.start(restoring: savedSchedule)
        await meetings?.start(store: store)
        await providers?.refreshConnections()
        await google?.start(restoring: googleDraft, operations: savedSchedule.operations)
        await scheduling?.reloadChoices()
        await reminders?.start()
        await attention?.start(store: store)
    }

    func resumeAfterSuspension() {
        attention?.wake()
        google?.requestRefresh(force: true)
        meetings?.refreshOptions()
        local?.requestRefresh()
        Task { [weak self] in
            await self?.reminders?.refreshPermission()
            await self?.license?.refreshIfDue()
        }
    }

    func browseToday() {
        let parts = Calendar.current.dateComponents([.year, .month, .day], from: .now)
        month = CalendarMonth(year: parts.year ?? 2026, month: parts.month ?? 1)
        selectedDay = parts.day ?? 1
        local?.browse(month)
    }

    func openMeeting(_ event: CanonicalOccurrence, meetOnly: Bool = false) {
        guard license?.canUseApp == true || isDevelopment else { request(license?.repairScreen ?? .purchase); return }
        guard let local else { return }
        let links = local.projection.links(for: event).filter { !meetOnly || $0.isGoogleMeet }
        meetings?.prepare(links, preferred: local.projection.link(for: event), occurrenceID: event.primary.id)
    }
    func openRoom(_ room: SavedRoom, chooseDestination: Bool = false) {
        guard license?.canUseApp == true || isDevelopment else { request(license?.repairScreen ?? .purchase); return }
        meetings?.prepare([room.link], preferred: room.link, roomID: room.id, chooseDestination: chooseDestination) }

    func openEvent(_ event: CanonicalOccurrence, from origin: EventOrigin) {
        eventOrigin = origin
        local?.selectedOccurrence = event
        if event.primary.span.isAllDay { request(.allDay) }
        else { request(event.writableIdentity == nil ? .readOnly : .event) }
    }

    var fixtureLabel: String? {
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains("--google-test-backend") { return "INTEGRATION TEST · CONTROLLED GOOGLE API · LICENSE FIXTURE" }
        if license?.fixture == true { return "INTEGRATION TEST · VOLATILE LICENSE FIXTURE" }
        if license?.unlockedFixture == true { return "INTEGRATION TEST · LICENSE ACCESS FIXTURE" }
        if isDevelopment { return "DEVELOPMENT PREVIEW · SAMPLE DATA" }
        if isControlledTest {
            return arguments.contains("--provider-test-backend") ? "INTEGRATION TEST · VOLATILE PROVIDER FIXTURES" : "INTEGRATION TEST · CONTROLLED CALENDAR DATA"
        }
        #endif
        return nil
    }

    func presentsPermissionRequest(_ screen: ScreenID) -> Bool {
        switch allowedScreen(screen) {
        case .permission: local?.permission == .notDetermined
        case .reminders, .reminderPermission, .newReminder: reminders?.permission == .notDetermined
        default: false
        }
    }

    var events: [AgendaItem] {
        switch agendaState {
        case .ready(let events), .stale(let events, _): events
        case .loading, .empty, .permissionDenied, .failed: []
        }
    }

    var browsedEvents: [AgendaItem] {
        #if DEBUG
        if month == CalendarMonth(year: 2026, month: 11), selectedDay == 19 {
            return DevelopmentFixtures.nextDayEvents
        }
        #endif
        return events
    }

    func moveMonth(_ offset: Int) {
        month = month.adding(months: offset)
        selectedDay = min(selectedDay, month.cells.compactMap { $0 }.last ?? 1)
        local?.browse(month)
    }

    func allowedScreen(_ screen: ScreenID) -> ScreenID {
        if isDevelopment || license?.canUseApp == true { return screen }
        let repair: Set<ScreenID> = [.purchase, .checkoutPending, .checkoutCanceled, .checkoutFailed, .licenseEntry, .licenseActivating, .licenseInvalid, .licenseActive, .restoreLicense, .deviceLimit, .licenseDeactivate, .offlineLicense, .licenseRecheckRequired, .licenseRevoked, .licenseSettings, .general, .appearance, .privacy, .diagnostics, .update, .accounts, .disconnect]
        return repair.contains(screen) ? screen : license?.repairScreen ?? .purchase
    }

    func requestSettings(_ screen: ScreenID) {
        guard allowedScreen(screen) == screen, let onSettingsRequest else { request(screen); return }
        onSettingsRequest(screen)
    }

    func request(_ proposed: ScreenID) {
        let screen = allowedScreen(proposed)
        if let onRequest { onRequest(screen) }
        else { model.screen = screen }
    }

    func unavailable(_ action: String, phase: Int) {
        #if DEBUG
        notice = "\(action) is implemented in Phase \(String(format: "%02d", phase)). This is a layout preview. No provider request, payment, or saved-data change has occurred."
        #else
        notice = "\(action) is not available in this build. No changes have been made."
        #endif
        showNotice = true
    }

    func togglePin() {
        keepAgendaPinned.toggle()
    }

    var keepAgendaPinned: Bool {
        get { model.popoverPolicy.isPinned }
        set {
            model.popoverPolicy.isPinned = newValue
            if !isDevelopment { preferences.set(newValue, forKey: "keepAgendaPinned") }
            onPinChange?()
        }
    }

    func close() { onClose?() }
}
