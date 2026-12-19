import Foundation
import Testing
@testable import MorrowCore

struct MeetingFlowTests {
    @Test(arguments: ["https://meet.google.com/abc-defg-hij", "https://meet.google.com/a-b-c?authuser=1", "meet.google.com/hello-project-call"])
    func recognizesOnlyValidatedMeetCalls(_ value: String) throws {
        let link = try MeetingURL(value)
        #expect(link.isGoogleMeet && link.provider == .google && link.openingLabel == "Join Google Meet")
    }
    @Test(arguments: ["http://meet.google.com/abc-defg-hij", "https://meet.google.com.evil.example/abc-defg-hij", "https://meet.google.com:444/abc-defg-hij", "https://meet.google.com/new", "https://meet.google.com/landing", "https://meet.google.com/%61bc-defg-hij", "https://zoom.us/j/123", "https://teams.microsoft.com/l/meetup-join/test", "https://meet.google.com/abc-defg-hij/extra"])
    func otherURLsNeverBecomeSupportedCalls(_ value: String) throws {
        let link = try MeetingURL(value)
        #expect(!link.isGoogleMeet && link.provider == nil && link.openingLabel == "Open link")
    }
    @Test func discoversMultipleDestinationsAndDeduplicatesStructuredAndTextLinks() throws {
        let meet = try MeetingURL("https://meet.google.com/abc-defg-hij")
        let links = MeetLinks.discover(structured: [meet], location: "https://meet.google.com/abc-defg-hij", notes: "Agenda https://example.com/doc and https://meet.google.com/xyz-abcd-efg")
        #expect(links.count == 3)
        #expect(links.filter(\.isGoogleMeet).count == 2)
        #expect(links.first == meet)
    }
    @Test func legacyHTTPIsPreservedButCannotBeOpened() throws {
        let legacy = try MeetingURL("http://example.com/old")
        #expect(!legacy.canOpenInBrowser)
        #expect(try JSONDecoder().decode(MeetingURL.self, from: JSONEncoder().encode(legacy)) == legacy)
    }
    @Test func newBookmarksAndOverridesRequireHTTPS() async throws {
        let fixture = try LocalFixture(); defer { fixture.cleanup() }
        let store = try await fixture.open()
        let http = try MeetingURL("http://example.com")
        await #expect(throws: LocalDataError.invalidURL) { try await store.saveRoom(SavedRoom(name: "Unsafe", link: http)) }
        await #expect(throws: LocalDataError.invalidURL) { try await store.setLocalLink(http, occurrenceID: "event") }
        #expect(try await store.state().rooms.isEmpty)
        #expect(try await store.state().localLinks.isEmpty)
    }
    @Test func versionFourUpgradeRetainsConnectionsCalendarAndDrafts() async throws {
        let fixture = try LocalFixture(); defer { fixture.cleanup() }
        let connection = ProviderConnection(subject: "fixture-subject", email: "fixture@example.com", credentialReference: "fixture-reference", scopes: GoogleScopes.required, calendars: [], selectedCalendarIDs: [])
        do {
            let store = try await fixture.open()
            try await store.commitProviderConnection(connection, replacing: nil)
            try await store.apply(LocalFixture.snapshot(), generation: await store.beginRefresh())
            var draft = MeetingDraft(); draft.title = "Draft from phase 03"; try await store.saveMeetingDraft(draft)
        }
        try fixture.legacySQL("DROP TABLE meeting_settings; DROP TABLE chosen_links; DROP TABLE google_calendar_cache; DROP TABLE google_operations; DROP TABLE google_associations; PRAGMA user_version=4;")
        let upgraded = try await fixture.open()
        #expect(try await upgraded.providerConnections() == [connection])
        #expect(try await upgraded.state().snapshots.count == 1)
        #expect(try await upgraded.meetingDraft()?.title == "Draft from phase 03")
        #expect(try await upgraded.meetingPreferences() == MeetingPreferences())
        #expect(try FileManager.default.contentsOfDirectory(atPath: fixture.directory.path).contains { $0.hasPrefix("pre-migration-v4-") })
    }
    @Test func overriddenAndChosenLinksPersistAndStaleChoiceFallsBack() async throws {
        let fixture = try LocalFixture(); defer { fixture.cleanup() }
        let store = try await fixture.open()
        var event = try LocalFixture.event()
        let alternate = try MeetingURL("https://meet.google.com/alternate-project-call")
        event.links.append(alternate)
        try await store.apply(LocalFixture.snapshot(events: [event]), generation: await store.beginRefresh())
        try await store.chooseLink(alternate, occurrenceID: event.id)
        let reopened = try await fixture.open()
        let state = try await reopened.state(), occurrence = try #require(state.visible.first)
        #expect(AgendaProjection(state: state).link(for: occurrence) == alternate)
        let override = try MeetingURL("https://meet.google.com/private-local-call")
        try await reopened.setLocalLink(override, occurrenceID: event.id)
        #expect(AgendaProjection(state: try await store.state()).link(for: occurrence) == override)
        try await store.removeLocalLink(occurrenceID: event.id)
        #expect(AgendaProjection(state: try await store.state()).link(for: occurrence) == alternate)
        event.links.removeAll { $0 == alternate }
        try await store.apply(LocalFixture.snapshot(events: [event]), generation: await store.beginRefresh())
        let latest = try await store.state()
        #expect(AgendaProjection(state: latest).link(for: try #require(latest.visible.first)) != alternate)
    }
    @Test func ordinaryLinksAndOtherServicesNeverBecomeNextMeet() throws {
        var event = try LocalFixture.event()
        event.links = [try MeetingURL("https://zoom.us/j/123")]
        let state = LocalState(snapshots: [try LocalFixture.snapshot(events: [event])])
        #expect(AgendaProjection(state: state).nextCall(now: LocalFixture.now) == nil)
    }
    @Test func routesRulesAndRoomOverridesRoundTripWithoutChangingCalendarOrDrafts() async throws {
        let fixture = try LocalFixture(); defer { fixture.cleanup() }
        let store = try await fixture.open()
        var draft = MeetingDraft(); draft.title = "Keep this draft"; try await store.saveMeetingDraft(draft)
        let meet = try MeetingURL("https://meet.google.com/abc-defg-hij")
        var preferences = MeetingPreferences()
        preferences.defaultRoute = .application(bundleID: "com.apple.Safari")
        preferences.rules = [try MeetLinkRule(pathPrefix: "/", label: "Work calls", route: .chromeProfile(directory: "Profile 1"))]
        preferences.roomRoutes["room"] = .systemDefault
        preferences.eventRoutes["occurrence"] = .application(bundleID: "com.google.Chrome")
        try await store.saveMeetingPreferences(preferences)
        let reopened = try await fixture.open()
        #expect(try await reopened.meetingPreferences() == preferences)
        #expect(preferences.route(for: meet) == .chromeProfile(directory: "Profile 1"))
        #expect(preferences.route(for: meet, roomID: "room") == .systemDefault)
        #expect(preferences.route(for: meet, occurrenceID: "occurrence") == .application(bundleID: "com.google.Chrome"))
        #expect(preferences.route(for: try MeetingURL("https://example.com")) == preferences.defaultRoute)
        #expect(try await reopened.meetingDraft()?.title == draft.title)
        #expect(try await reopened.state().snapshots.isEmpty)
    }
    @Test(arguments: ["../Default", "--user-data-dir=/tmp/evil", "Profile 1/../Default", "/tmp/profile", "Profile x"])
    func profileRoutesRejectPathsAndArguments(_ directory: String) { #expect(!BrowserRoute.validChromeDirectory(directory)) }
    @Test func ruleCannotRelaxProviderHostOrUseExecutableRouting() throws {
        #expect(throws: LocalDataError.invalidURL) { try MeetLinkRule(pathPrefix: "https://evil.example", label: "Meet", route: .systemDefault) }
        #expect(throws: LocalDataError.invalidURL) { try MeetLinkRule(pathPrefix: "/new", label: "Meet", route: .systemDefault) }
        #expect(throws: LocalDataError.invalidURL) { try MeetLinkRule(pathPrefix: "/", label: "Meet", route: .application(bundleID: "com.apple.Terminal")) }
        #expect(throws: LocalDataError.invalidURL) { try MeetLinkRule(pathPrefix: "/", label: "", route: .systemDefault) }
    }
    @Test func shortcutValidationAndSerialization() throws {
        let chord = ShortcutChord(keyCode: 46, modifiers: [.control, .option, .command], keyLabel: "M")
        #expect(chord.isAllowed && chord.display == "⌃⌥⌘M")
        #expect(try JSONDecoder().decode(ShortcutChord.self, from: JSONEncoder().encode(chord)) == chord)
        #expect(!ShortcutChord(keyCode: 53, modifiers: .command, keyLabel: "Escape").isAllowed)
        #expect(!ShortcutChord(keyCode: 12, modifiers: .command, keyLabel: "Q").isAllowed)
        #expect(!ShortcutChord(keyCode: 46, modifiers: [], keyLabel: "M").isAllowed)
    }
}
