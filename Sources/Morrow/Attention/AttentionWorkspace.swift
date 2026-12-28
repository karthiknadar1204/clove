import AppKit
import Observation
import MorrowCore

@Observable
@MainActor
final class AttentionWorkspace {
    var preferences = AttentionPreferences()
    private(set) var notificationStatus: NativeNotificationStatus = .notDetermined
    private(set) var loginStatus: NativeLoginItemStatus = .notRegistered
    private(set) var isBusy = false
    var message: String?
    var previewPrivateTitles = false
    var pendingAutoCalendar: String?
    private(set) var autoOpenDeadline: Date?
    var statusMode: AttentionStatusMode
    var agendaDensity: AttentionAgendaDensity
    private(set) var events: [AttentionEvent] = []
    private var selectedAliases = Set<String>()
    private var previewEvent: AttentionEvent?
    private var clockNow = Date()
    @ObservationIgnored weak var session: ShellSession?
    @ObservationIgnored let notifications: any MeetingNotificationClient
    @ObservationIgnored let login: any LoginItemClient
    @ObservationIgnored let defaults: UserDefaults
    @ObservationIgnored var store: LocalStore?
    @ObservationIgnored var journal = AttentionJournal()
    @ObservationIgnored private var lastSavedState: AttentionPersistentState?
    @ObservationIgnored var onFullScreen: (() -> Void)?
    @ObservationIgnored var onCloseFullScreen: (() -> Void)?
    @ObservationIgnored private var pump: Task<Void, Never>?
    @ObservationIgnored private var timer: Task<Void, Never>?
    @ObservationIgnored private var dirty = false
    @ObservationIgnored private var started = false
    @ObservationIgnored private var suspended = false
    @ObservationIgnored private var freshAfter: Date?
    @ObservationIgnored private var generation = 0
    @ObservationIgnored private var redactPending = false
    @ObservationIgnored private var responses: [NativeMeetingResponse] = []
    @ObservationIgnored private var delivered = Set<String>()
    @ObservationIgnored private var countdownRecord: String?
    @ObservationIgnored var controlledNow: Date?
    @ObservationIgnored var controlledEventOverride: [AttentionEvent]?
    #if DEBUG
    @ObservationIgnored var acceptanceEventAliases: Set<String>?
    #endif

    init(session: ShellSession, defaults: UserDefaults, notifications: any MeetingNotificationClient, login: any LoginItemClient) {
        self.session = session; self.defaults = defaults; self.notifications = notifications; self.login = login
        statusMode = AttentionStatusMode(rawValue: defaults.string(forKey: "attention.statusMode") ?? "") ?? .nextMeeting
        agendaDensity = AttentionAgendaDensity(rawValue: defaults.string(forKey: "attention.density") ?? "") ?? .comfortable
        notifications.onResponse = { [weak self] response in self?.responses.append(response); self?.inputsChanged() }
        notifications.onDelivered = { [weak self] token in self?.delivered.insert(token); self?.inputsChanged() }
        notifications.shouldPresent = { [weak self] token in self?.canPresent(token) == true }
    }

    var now: Date { controlledNow ?? clockNow }
    var usesControlledClock: Bool { controlledNow != nil }
    var current: AttentionEvent? { previewEvent ?? events.first { !$0.aliases.isDisjoint(with: selectedAliases) } }
    var next: AttentionEvent? { events.first { !$0.isAllDay && $0.start > now } }
    var ongoing: AttentionEvent? { events.first { !$0.isAllDay && $0.start <= now && $0.end > now } }
    var notificationsAllowed: Bool { notificationStatus.canDeliver }
    var notificationStatusText: String {
        switch notificationStatus.authorization {
        case .notDetermined: "Not requested"
        case .denied: "Disabled in macOS"
        case .authorized, .provisional, .ephemeral: notificationStatus.canDeliver ? "Enabled in macOS" : "Alerts disabled in macOS"
        case .unknown: "Check macOS settings"
        }
    }
    var loginEnabled: Bool { loginStatus.isEnabled }
    var loginStatusText: String {
        switch loginStatus {
        case .enabled: "Starts when you log in"
        case .requiresApproval: "Approval needed in Login Items"
        case .notRegistered: "Off"
        case .notFound: "Not registered yet"
        case .unknown: "Check Login Items settings"
        }
    }
    var calendars: [AttentionCalendarChoice] {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--phase09-test-backend") {
            return [.init(id: "test-work", label: "Test work calendar", autoOpen: preferences.autoOpenCalendars.contains("test-work"))]
        }
        #endif
        guard let local = session?.local else { return [] }
        let selected = local.readableState.snapshots.flatMap(\.calendars).filter(\.isSelected)
        let choices: [AttentionCalendarChoice] = selected.map { calendar in
            AttentionCalendarChoice(id: calendar.key, label: calendar.name + " · " + calendar.sourceName,
                                    autoOpen: preferences.autoOpenCalendars.contains(calendar.key))
        }
        return choices.sorted { $0.label.localizedStandardCompare($1.label) == .orderedAscending }
    }
    var openingDestinationText: String {
        guard let link = current?.meetURL, let meetings = session?.meetings else { return "Your saved browser destination" }
        let routingID = current.flatMap { canonical($0)?.primary.id } ?? current?.id
        return meetings.routeName(meetings.preferences.route(for: link, occurrenceID: routingID))
    }
    var redactedDiagnostics: String {
        "Notifications: \(notificationStatus.authorization.rawValue) · Pending journal claims: \(journal.notificationClaims.filter { $0.state == .enqueued }.count) · Auto-open calendars: \(preferences.autoOpenCalendars.count) · Login item: \(loginStatus.rawValue)"
    }
    var systemEnabled: Bool { preferences.systemEnabled }
    var fullScreen: Bool { get { preferences.fullScreen } set { preferences.fullScreen = newValue } }
    var paused: Bool { get { preferences.paused } set { preferences.paused = newValue } }
    var sound: Bool { get { preferences.sound } set { preferences.sound = newValue } }
    var leadMinutes: Int { get { preferences.leadMinutes } set { preferences.leadMinutes = newValue } }
    var snoozeMinutes: Int { get { preferences.snoozeMinutes } set { preferences.snoozeMinutes = newValue } }
    var cancelCountdown: Bool { get { preferences.cancelCountdown } set { preferences.cancelCountdown = newValue } }

    func start(store: LocalStore?) async {
        self.store = store
        do {
            if let state = try await store?.attentionState() { preferences = state.preferences; journal = state.journal; lastSavedState = state }
            if let operations = try await store?.appleSchedulingOperations() {
                for payload in operations {
                    if let intent = try? JSONDecoder().decode(AppleSchedulingIntent.self, from: payload), intent.state == .succeeded, intent.kind == "edit", let result = intent.result {
                        var aliases = AttentionEventMapping.aliases(result)
                        if let original = intent.original { aliases.formUnion(AttentionEventMapping.aliases(original)) }
                        journal.mergeAliases(aliases, now: intent.createdAt)
                    }
                }
            }
            notificationStatus = await notifications.status(); loginStatus = login.status()
            started = true; inputsChanged(); await pump?.value
            prepareControlledScreen()
        } catch { message = "Meeting alert preferences could not be read. Automatic actions are paused."; await notifications.removeAll() }
    }
    func refreshStatus() async {
        notificationStatus = await notifications.status(); loginStatus = login.status(); inputsChanged()
    }
    func setSystemEnabled(_ enabled: Bool) async {
        guard !isBusy else { return }
        isBusy = true; defer { isBusy = false }
        do {
            if enabled && notificationStatus.authorization == .notDetermined { notificationStatus = try await notifications.requestAuthorization() }
            preferences.systemEnabled = enabled; preferencesChanged()
            if enabled && !notificationsAllowed { session?.request(.notificationBlocked) }
        } catch { message = "macOS could not enable reminders. Review notification settings and try again." }
    }
    func setLoginEnabled(_ enabled: Bool) async {
        guard !isBusy else { return }; isBusy = true; defer { isBusy = false }
        do { loginStatus = try await login.setEnabled(enabled) }
        catch { loginStatus = login.status(); message = "Login item could not be changed. Review Login Items in macOS." }
    }
    func preferencesChanged() {
        defaults.set(statusMode.rawValue, forKey: "attention.statusMode")
        defaults.set(agendaDensity.rawValue, forKey: "attention.density")
        inputsChanged()
    }
    func privacyChanged() { redactPending = true; inputsChanged() }
    func inputsChanged() {
        generation += 1; dirty = true
        guard started, pump == nil else { return }
        pump = Task { [weak self] in
            guard let self else { return }
            while dirty && !Task.isCancelled { dirty = false; await synchronize() }
            pump = nil
        }
    }
    func suspend() {
        suspended = true; timer?.cancel(); autoOpenDeadline = nil; countdownRecord = nil; onCloseFullScreen?(); inputsChanged()
    }
    func wake() { suspended = false; freshAfter = Date(); inputsChanged() }
    @discardableResult
    func flush() async -> Bool {
        guard started else { return true }
        await pump?.value
        return await persist()
    }
    func stop() async { timer?.cancel(); _ = await flush(); started = false; onCloseFullScreen?() }

    func preview(privateTitles: Bool = false) {
        previewPrivateTitles = privateTitles; previewEvent = next ?? ongoing ?? sampleEvent()
        message = "Preview only. No notification or browser opening is scheduled by this preview."
        session?.request(privateTitles ? .privateAlert : .reminder)
    }
    func previewFullScreen(privateTitles: Bool = false) {
        previewPrivateTitles = privateTitles; previewEvent = next ?? ongoing ?? sampleEvent()
        message = "Preview only"; onFullScreen?()
    }
    func showCurrent(eventID: String) {
        guard let event = events.first(where: { $0.id == eventID }) else { return }
        previewEvent = nil; previewPrivateTitles = false; selectedAliases = event.aliases
        session?.request(!event.isAllDay && event.start <= now ? .active : .reminder)
    }
    func join() {
        guard let event = current, !event.isAllDay, let link = event.meetURL, session?.license?.canUseApp == true else { return }
        onCloseFullScreen?(); previewEvent = nil
        session?.meetings?.prepare([link], preferred: link, occurrenceID: canonical(event)?.primary.id ?? event.id)
    }
    func showDetails() {
        guard let event = current, let canonical = canonical(event) else { message = "Preview events have no saved details."; return }
        onCloseFullScreen?(); session?.openEvent(canonical, from: .meetings)
    }
    func copyLink() {
        guard let value = current?.meetURL?.url?.absoluteString else { return }
        NSPasteboard.general.clearContents(); NSPasteboard.general.setString(value, forType: .string)
        message = "Google Meet link copied."
    }
    func snooze() { interact(.snooze) }
    func dismiss() { interact(.dismiss) }
    func mute() { interact(.mute) }
    func mutedState(for event: CanonicalOccurrence) -> Bool? {
        guard events.contains(where: { $0.id == event.id }) else { return nil }
        return journal.record(aliases: AttentionEventMapping.aliases(event))?.muted
    }

    func mute(event: CanonicalOccurrence) {
        let aliases = AttentionEventMapping.aliases(event)
        guard let row = journal.record(aliases: aliases) else { return }
        journal.mute(recordID: row.id, now: now); inputsChanged()
    }
    func requestAutoOpen(calendarID: String) {
        guard calendars.contains(where: { $0.id == calendarID }) else { return }
        pendingAutoCalendar = calendarID; autoOpenDeadline = nil; session?.request(.autoOpen)
    }
    func confirmAutoOpen() {
        guard let id = pendingAutoCalendar, calendars.contains(where: { $0.id == id }) else { return }
        preferences.autoOpenCalendars.insert(id); pendingAutoCalendar = nil; preferencesChanged(); session?.request(.notifications)
    }
    func keepManual() { pendingAutoCalendar = nil; session?.request(.notifications) }
    func disableAutoOpen(calendarID: String) { preferences.autoOpenCalendars.remove(calendarID); preferencesChanged() }
    func cancelAutomaticOpen() {
        if let record = countdownRecord { journal.cancelAutoOpen(recordID: record, now: now) }
        autoOpenDeadline = nil; countdownRecord = nil; inputsChanged(); session?.request(.today)
    }
    func manualOpened(occurrenceID: String?) {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--phase09-test-backend"), let event = events.first(where: { $0.id == occurrenceID }) {
            journal.recordManualOpen(aliases: event.aliases, now: now); inputsChanged(); return
        }
        #endif
        guard let id = occurrenceID, let event = session?.local?.readableState.visible.first(where: { $0.id == id || $0.records.contains(where: { $0.id == id }) }) else { return }
        journal.recordManualOpen(aliases: AttentionEventMapping.aliases(event), now: now); inputsChanged()
    }
    func prepareManualOpen(occurrenceID: String?) async -> Bool {
        guard let id = occurrenceID else { return true }
        let event = events.first { $0.id == id || canonical($0)?.records.contains(where: { $0.id == id }) == true }
        guard let event else { return true }
        journal.recordManualOpen(aliases: event.aliases, now: now)
        inputsChanged(); await pump?.value
        return await persist()
    }
    func rememberAppleIdentity(_ result: AppleEventDetails, original: AppleEventDetails?) async {
        var aliases = AttentionEventMapping.aliases(result)
        if let original { aliases.formUnion(AttentionEventMapping.aliases(original)) }
        journal.mergeAliases(aliases, now: now)
        inputsChanged(); await pump?.value
    }
    func waitForIdle() async { await pump?.value }
    func openNotificationSettings() { notifications.openSettings() }
    func openLoginSettings() { login.openSettings() }

    private enum Interaction { case snooze, dismiss, mute }
    private func interact(_ action: Interaction) {
        if previewEvent != nil { previewEvent = nil; previewPrivateTitles = false; onCloseFullScreen?(); session?.request(.today); return }
        guard let event = current, let row = journal.record(aliases: event.aliases) else { return }
        switch action {
        case .snooze: if !journal.snooze(recordID: row.id, minutes: snoozeMinutes, now: now) { message = "This event ends before the snooze time."; return }
        case .dismiss: journal.dismiss(recordID: row.id, now: now)
        case .mute: journal.mute(recordID: row.id, now: now)
        }
        onCloseFullScreen?(); inputsChanged(); session?.request(.today)
    }
    private func canonical(_ event: AttentionEvent) -> CanonicalOccurrence? {
        session?.local?.readableState.visible.first { !AttentionEventMapping.aliases($0).isDisjoint(with: event.aliases) }
    }
    private func sampleEvent() -> AttentionEvent {
        .init(id: "attention-preview", aliases: ["attention-preview"], calendarKeys: ["preview"], title: "Meeting reminder preview", calendarLabel: "Preview calendar", start: now.addingTimeInterval(300), end: now.addingTimeInterval(2100), fresh: false)
    }
    private func currentNotice(_ token: String) -> (AttentionAction, AttentionEvent)? {
        guard session?.license?.canUseApp == true, let action = journal.action(token: token), action.kind == .notification,
              let event = events.first(where: { !$0.aliases.isDisjoint(with: action.aliases) }),
              event.start == action.start, event.end > (controlledNow ?? Date()), let row = journal.record(id: action.recordID),
              !row.muted, !row.dismissed, event.reminder == row.reminder,
              let fireDate = event.reminderDate(leadMinutes: preferences.leadMinutes),
              action.fireDate == (row.snoozedUntil ?? fireDate) else { return nil }
        return (action, event)
    }
    private func canPresent(_ token: String) -> Bool {
        !redactPending && !suspended && preferences.systemEnabled && !preferences.paused && currentNotice(token)?.1.fresh == true
    }
    private func persist() async -> Bool {
        guard let store else { message = "Local storage is unavailable. Automatic actions are paused."; return false }
        let state = AttentionPersistentState(preferences: preferences, journal: journal)
        if state == lastSavedState { return true }
        do { try await store.saveAttentionState(state); lastSavedState = state; return true }
        catch { message = "Meeting alerts could not be saved. Automatic actions are paused."; return false }
    }

    private func synchronize() async {
        timer?.cancel(); clockNow = Date()
        let revision = generation
        if redactPending { await notifications.removeAll(); redactPending = false }
        if let local = session?.local {
            events = AttentionEventMapping.events(local: local, providers: session?.providers, now: now, after: freshAfter,
                                                 reminderFor: reminder(for:))
        }
        #if DEBUG
        if let acceptanceEventAliases { events = events.filter { !$0.aliases.isDisjoint(with: acceptanceEventAliases) } }
        #endif
        installControlledEvents()
        events.sort { ($0.start, $0.id) < ($1.start, $1.id) }
        for token in delivered { journal.markNotificationDelivered(token: token, now: now) }
        delivered = []
        for response in responses { handle(response) }
        responses = []
        do {
            let allowed = !suspended && session?.license?.canUseApp == true
            let plan = try journal.reconcile(events: events, preferences: preferences, now: now, licensed: allowed, notificationsAllowed: notificationsAllowed)
            let actions = Array(plan.notifications.prefix(48))
            let notices = actions.compactMap { action -> NativeMeetingNotice? in
                guard let event = events.first(where: { $0.id == action.eventID }), journal.claim(action, now: now) else { return nil }
                let privateTitle = event.isAllDay ? "All-day event" : "Your meeting is coming up"
                let subtitle = event.isAllDay ? "Morrow · Event reminder" : "Morrow · Meeting reminder"
                let body = event.isAllDay ? AttentionText.interval(event) : "Scheduled for " + event.start.formatted(date: .omitted, time: .shortened)
                return NativeMeetingNotice(identifier: action.id, title: session?.privateTitles == true ? privateTitle : event.title,
                                           subtitle: subtitle, body: body, fireDate: max(action.fireDate, now.addingTimeInterval(1)),
                                           sound: preferences.sound, token: action.id, showsJoinButton: !event.isAllDay && event.meetURL != nil)
            }
            guard await persist() else { await notifications.removeAll(); return }
            guard revision == generation else { dirty = true; return }
            try await notifications.synchronize(notices, retaining: plan.retainedNotificationIDs)
            guard revision == generation else { dirty = true; return }
            if let action = plan.fullScreen.first(where: { $0.fireDate <= now }), journal.claim(action, now: now), await persist(), revision == generation {
                selectedAliases = action.aliases; previewEvent = nil; previewPrivateTitles = false; onFullScreen?()
            }
            guard revision == generation else { dirty = true; return }
            await handleAutomaticOpening(plan.autoOpen, revision: revision)
            if previewEvent == nil && (current == nil || !allowed || !preferences.fullScreen || preferences.paused || current?.fresh == false || current?.reminder == .off) { onCloseFullScreen?() }
            let tick = statusMode == .iconOnly ? nil : Date(timeIntervalSince1970: (floor(now.timeIntervalSince1970 / 60) + 1) * 60)
            armTimer([plan.nextWake, tick, autoOpenDeadline].compactMap { $0 }.filter { $0 > now }.min())
            session?.onStatusChange?(); writeControlledReport()
        } catch { message = "Meeting alerts could not be updated. Automatic actions are paused."; await notifications.removeAll() }
    }

    private func handle(_ response: NativeMeetingResponse) {
        guard let (action, event) = currentNotice(response.token) else { return }
        selectedAliases = event.aliases; previewEvent = nil; previewPrivateTitles = false
        switch response.action {
        case .join: join()
        case .open: session?.request(!event.isAllDay && event.start <= now ? .active : .reminder)
        case .snooze: journal.snooze(recordID: action.recordID, minutes: snoozeMinutes, now: now)
        case .dismiss: journal.dismiss(recordID: action.recordID, now: now)
        }
    }
    private func handleAutomaticOpening(_ actions: [AttentionAction], revision: Int) async {
        guard let action = actions.first, let event = events.first(where: { $0.id == action.eventID }), let link = event.meetURL else {
            autoOpenDeadline = nil; countdownRecord = nil; return
        }
        if let countdown = action.countdownDate, countdown <= now {
            if countdownRecord != action.recordID {
                let deadline = now < action.start ? action.start : now.addingTimeInterval(10)
                guard deadline <= action.start.addingTimeInterval(60) else {
                    journal.cancelAutoOpen(recordID: action.recordID, now: now); _ = await persist(); return
                }
                countdownRecord = action.recordID; autoOpenDeadline = deadline; selectedAliases = event.aliases
                previewEvent = nil; previewPrivateTitles = false; session?.request(.autoOpen)
            }
            guard autoOpenDeadline.map({ $0 <= now }) == true else { return }
        }
        guard action.fireDate <= now, revision == generation, !suspended, session?.license?.canUseApp == true,
              event.fresh, let meetings = session?.meetings, !meetings.isOpening, journal.claim(action, now: now) else { return }
        guard await persist(), revision == generation else { return }
        autoOpenDeadline = nil; countdownRecord = nil; onCloseFullScreen?()
        do { try await meetings.openAutomatically(link, occurrenceID: canonical(event)?.primary.id ?? event.id); journal.markAutoOpenResult(token: action.id, opened: true) }
        catch { journal.markAutoOpenResult(token: action.id, opened: false); message = "The meeting could not open automatically. You can still join from the agenda." }
        _ = await persist()
    }
    private func armTimer(_ date: Date?) {
        guard !suspended, controlledNow == nil, let date else { return }
        let delay = max(0.05, date.timeIntervalSinceNow)
        timer = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(delay)); self?.inputsChanged() }
            catch is CancellationError { }
            catch { }
        }
    }
    private func installControlledEvents() {
        #if DEBUG
        guard ProcessInfo.processInfo.arguments.contains("--phase09-test-backend") else { return }
        if let controlledEventOverride { events = controlledEventOverride; return }
        if controlledNow == nil { controlledNow = Date() }
        let active = ProcessInfo.processInfo.arguments.contains("--attention-active")
        let start = now.addingTimeInterval(active ? -300 : 300)
        events = [.init(id: "attention-test", aliases: ["attention-test"], calendarKeys: ["test-work"], title: "Design review", calendarLabel: "Test work calendar",
                        start: start, end: start.addingTimeInterval(1800), meetURL: try? MeetingURL("https://meet.google.com/abc-defg-hij"), fresh: true)]
        #endif
    }
    private func prepareControlledScreen() {
        #if DEBUG
        guard ProcessInfo.processInfo.arguments.contains("--phase09-test-backend") else { return }
        let args = ProcessInfo.processInfo.arguments
        if args.contains("--attention-settings") { session?.request(.notifications) }
        else if args.contains("--attention-auto-open") { requestAutoOpen(calendarID: "test-work") }
        else if let event = events.first {
            if args.contains("--attention-private") { selectedAliases = event.aliases; previewPrivateTitles = true; session?.privateTitles = true; session?.request(.privateAlert) }
            else if args.contains("--attention-active") { showCurrent(eventID: event.id) }
            else if args.contains("--attention-reminder") { showCurrent(eventID: event.id) }
        }
        writeControlledReport()
        #endif
    }
    private func writeControlledReport() {
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        guard args.contains("--phase09-test-backend"), let index = args.firstIndex(of: "--attention-report"), args.indices.contains(index + 1) else { return }
        let report: [String: Any] = ["system_enabled": preferences.systemEnabled, "full_screen": preferences.fullScreen, "paused": preferences.paused,
            "lead_minutes": preferences.leadMinutes, "snooze_minutes": preferences.snoozeMinutes, "auto_open_calendar_count": preferences.autoOpenCalendars.count,
            "snoozed_count": journal.records.filter { $0.snoozedUntil != nil }.count, "dismissed_count": journal.records.filter(\.dismissed).count,
            "muted_count": journal.records.filter(\.muted).count, "notification_permission_requests": (notifications as? ControlledMeetingNotificationClient)?.authorizationRequests ?? 0,
            "browser_open_count": journal.autoOpenClaims.filter { $0.state == .opened }.count + journal.manualOpenClaims.count]
        if let data = try? JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted, .sortedKeys]) { try? data.write(to: URL(fileURLWithPath: args[index + 1]), options: .atomic) }
        #endif
    }
}
