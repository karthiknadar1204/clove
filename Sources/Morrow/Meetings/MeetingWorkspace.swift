import AppKit
import Observation
import MorrowCore

@Observable
@MainActor
final class MeetingWorkspace {
    var preferences = MeetingPreferences()
    private(set) var options: [BrowserOption] = []
    private(set) var choices: [MeetingURL] = []
    private(set) var openingLink: MeetingURL?
    private(set) var openingRoute: BrowserRoute = .systemDefault
    private(set) var isOpening = false
    private(set) var opened = false
    private(set) var error: String?
    var selectedRoute: BrowserRoute = .systemDefault
    var roomID: String?
    var occurrenceID: String?
    var ruleLabel = ""
    var rulePath = "/"
    var ruleRoute: BrowserRoute = .systemDefault
    var onRequest: ((ScreenID) -> Void)?
    private var store: LocalStore?
    private let launcher: any BrowserLaunching
    var onSaved: (() -> Void)?
    var onOpened: ((String?) -> Void)?
    var beforeOpen: ((String?) async -> Bool)?
    #if DEBUG
    private(set) var acceptedAutomaticOpenCount = 0
    #endif
    private var preferenceSave: Task<Void, Never>?
    private var task: Task<Void, Never>?
    private var generation = UUID()

    init(controlled: Bool = false) {
        #if DEBUG
        launcher = controlled && !ProcessInfo.processInfo.arguments.contains("--real-browser") ? DevelopmentBrowserLauncher() : BrowserLauncher()
        #else
        launcher = BrowserLauncher()
        #endif
        refreshOptions()
    }
    func start(store: LocalStore?) async {
        self.store = store
        do {
            if let store { preferences = try await store.meetingPreferences() }
            let saved = [preferences.defaultRoute] + Array(preferences.roomRoutes.values) + Array(preferences.eventRoutes.values) + preferences.rules.map(\.route)
            for route in saved where !options.contains(where: { $0.route == route }) {
                if case .chromeProfile(let directory) = route, route.isValid { options.append(BrowserOption(route: route, name: "Chrome · " + directory)) }
            }
            error = nil
        }
        catch { self.error = "Routing settings could not be read. Your other local data is kept." }
    }
    func refreshOptions(includeProfiles: Bool = false) {
        #if DEBUG
        if launcher is DevelopmentBrowserLauncher {
            options = [BrowserOption(route: .systemDefault, name: "System default browser"), BrowserOption(route: .application(bundleID: "com.apple.Safari"), name: "Safari · current session"), BrowserOption(route: .chromeProfile(directory: "Profile 1"), name: "Chrome · TEST Work")]; return
        }
        #endif
        let previousProfiles = options.filter { if case .chromeProfile = $0.route { true } else { false } }
        options = BrowserCatalog.options(includeProfiles: includeProfiles)
        if !includeProfiles { options += previousProfiles.filter { !options.contains($0) } }
    }
    func routeName(_ route: BrowserRoute) -> String { options.first { $0.route == route }?.name ?? "Unavailable saved destination" }
    func label(for link: MeetingURL) -> String {
        guard link.isGoogleMeet else { return "Web link" }
        return preferences.rules.sorted { $0.pathPrefix.count > $1.pathPrefix.count }.first { $0.matches(link) }?.label ?? "Google Meet"
    }
    func flushPendingPreferences() async { await preferenceSave?.value }
    func prepare(_ links: [MeetingURL], preferred: MeetingURL?, occurrenceID: String? = nil, roomID: String? = nil, chooseDestination: Bool = false) {
        task?.cancel(); generation = UUID(); isOpening = false; openingLink = nil
        choices = links.filter(\.canOpenInBrowser); self.occurrenceID = occurrenceID; self.roomID = roomID
        error = nil; opened = false
        guard !choices.isEmpty else { error = LinkOpeningError.unsafeURL.message; onRequest?(.opening); return }
        if choices.count > 1 || chooseDestination {
            openingLink = preferred.flatMap { choices.contains($0) ? $0 : nil } ?? choices[0]
            selectedRoute = preferences.route(for: openingLink!, roomID: roomID, occurrenceID: occurrenceID)
            onRequest?(.linkChoices)
        } else { open(choices[0], route: preferences.route(for: choices[0], roomID: roomID, occurrenceID: occurrenceID)) }
    }
    func choose(_ link: MeetingURL) {
        openingLink = link; selectedRoute = preferences.route(for: link, roomID: roomID, occurrenceID: occurrenceID)
    }
    func openChoice() {
        guard let link = openingLink else { return }
        open(link, route: selectedRoute, remember: true)
    }
    func open(_ link: MeetingURL, route: BrowserRoute, remember: Bool = false) {
        task?.cancel(); let token = UUID(); generation = token
        openingLink = link; openingRoute = route; opened = false; isOpening = true; error = nil
        onRequest?(.opening)
        let savedOccurrenceID = occurrenceID, savedRoomID = roomID
        task = Task { [weak self] in
            guard let self else { return }
            defer { if generation == token { isOpening = false } }
            do {
                try Task.checkCancellation()
                guard generation == token else { return }
                guard link.canOpenInBrowser, route.isValid else { throw LinkOpeningError.unsafeURL }
                if remember, let store {
                    if let savedOccurrenceID { try await store.chooseLink(link, occurrenceID: savedOccurrenceID); preferences.eventRoutes[savedOccurrenceID] = route }
                    if let savedRoomID { preferences.roomRoutes[savedRoomID] = route }
                    try await store.saveMeetingPreferences(preferences)
                    onSaved?()
                }
                try Task.checkCancellation()
                if let beforeOpen, !(await beforeOpen(savedOccurrenceID)) { throw LinkOpeningError.unsafeURL }
                guard generation == token, !Task.isCancelled else { return }
                try await launcher.open(link, route: route)
                guard generation == token, !Task.isCancelled else { return }
                opened = true
                onOpened?(savedOccurrenceID)
            } catch is CancellationError { }
            catch { if generation == token { self.error = (error as? LinkOpeningError)?.message ?? "The destination could not be saved or opened. Your local data is kept." } }
        }
    }
    func savePreferences() {
        guard let store else { error = "Local storage is unavailable."; return }
        let value = preferences
        preferenceSave?.cancel()
        preferenceSave = Task {
            do { try await store.saveMeetingPreferences(value); self.error = nil }
            catch is CancellationError { }
            catch { self.error = "Routing changes could not be saved. Try again." }
        }
    }
    func openAutomatically(_ link: MeetingURL, occurrenceID: String) async throws {
        guard !isOpening, link.isGoogleMeet, link.canOpenInBrowser else { throw LinkOpeningError.unsafeURL }
        let route = preferences.route(for: link, occurrenceID: occurrenceID)
        guard route.isValid else { throw LinkOpeningError.unsafeURL }
        isOpening = true
        defer { isOpening = false }
        try Task.checkCancellation()
        try await launcher.open(link, route: route)
        #if DEBUG
        acceptedAutomaticOpenCount += 1
        #endif
    }
    func addRule() {
        do {
            let rule = try MeetLinkRule(pathPrefix: rulePath, label: ruleLabel, route: ruleRoute)
            preferences.rules.removeAll { $0.pathPrefix == rule.pathPrefix }
            preferences.rules.append(rule); ruleLabel = ""; rulePath = "/"; savePreferences()
        } catch { self.error = "Use / for all Meet calls, or a full /abc-defg-hij path. Enter a label up to 48 characters." }
    }
    func removeRule(_ id: String) { preferences.rules.removeAll { $0.id == id }; savePreferences() }
    func stop() { generation = UUID(); task?.cancel(); preferenceSave?.cancel() }
}
