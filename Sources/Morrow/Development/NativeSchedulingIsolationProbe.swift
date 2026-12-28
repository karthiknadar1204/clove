#if DEBUG
import EventKit
import Foundation
import MorrowCore

@MainActor
enum NativeSchedulingIsolationProbe {
    static func run(session: ShellSession, to output: URL) async {
        var checks: [String: Bool] = [:]
        var counts: [String: Int] = [:]
        let directory = output.deletingLastPathComponent().appendingPathComponent("isolation-" + UUID().uuidString, isDirectory: true)
        var local: LocalWorkspace?
        var providers: ProviderWorkspace?
        do {
            guard !session.isControlledTest, !session.isDevelopment, session.license?.canUseApp == true,
                  session.license?.fixture == false, session.license?.unlockedFixture == false,
                  EKEventStore.authorizationStatus(for: .event) == .fullAccess else { throw SchedulingError.permission }
            let calendars = try await AppleCalendarActions().calendars()
            counts["real_writable_calendar_count"] = calendars.count
            checks["native_calendar_positive_control"] = !calendars.isEmpty
            guard !calendars.isEmpty else { throw SchedulingError.notFound }
            let fixtureLocal = LocalWorkspace(directory: directory, source: DevelopmentCalendarSource(denied: true, failing: false))
            local = fixtureLocal
            await fixtureLocal.start()
            guard let store = fixtureLocal.store else { throw SchedulingError.storage }
            let fixtureProviders = ProviderWorkspace(directory: directory, controlledTest: true)
            providers = fixtureProviders
            let connections = try await store.providerConnections()
            fixtureProviders.restore(connections, from: store)
            await fixtureProviders.refreshConnections()
            let clock = ContinuousClock()
            for expectedCount in 1...2 {
                fixtureProviders.authorize(capability: .editOwnedEvents)
                let deadline = clock.now.advanced(by: .seconds(8))
                while fixtureProviders.isAuthorizing && clock.now < deadline { try await Task.sleep(for: .milliseconds(50)) }
                guard !fixtureProviders.isAuthorizing, fixtureProviders.connections.count == expectedCount else { throw ProviderError.timedOut }
            }
            let scheduling = SchedulingWorkspace(local: fixtureLocal, providers: fixtureProviders,
                                                 client: DevelopmentGoogleWorkspaceClient(), nativeCalendarEnabled: false)
            await scheduling.start()
            let choices = scheduling.choices
            let expected = Set(["Test calendar · one@example.test", "Test calendar · two@example.test"])
            counts["fixture_choice_count"] = choices.count
            counts["fixture_google_choice_count"] = choices.filter { if case .google = $0.destination { true } else { false } }.count
            counts["fixture_eventkit_choice_count"] = choices.filter { if case .eventKit = $0.destination { true } else { false } }.count
            checks["exact_two_fixture_choices"] = choices.count == 2
            checks["expected_fixture_names_only"] = Set(choices.map(\.name)) == expected
            checks["all_choices_are_google"] = choices.allSatisfy { if case .google = $0.destination { true } else { false } }
            checks["no_native_calendar_choices"] = !choices.contains { if case .eventKit = $0.destination { true } else { false } }
            checks["fixture_calendar_permission_denied"] = fixtureLocal.permission == .denied
            checks["no_fixture_calendar_cache"] = fixtureLocal.state.snapshots.isEmpty
            checks["no_provider_mutations"] = try await store.googleOperations().isEmpty
            checks["setup_completed"] = true
        } catch {
            checks["setup_completed"] = false
        }
        local?.stop()
        providers?.stop()
        do {
            if FileManager.default.fileExists(atPath: directory.path) { try FileManager.default.removeItem(at: directory) }
            checks["fixture_directory_removed"] = !FileManager.default.fileExists(atPath: directory.path)
        } catch { checks["fixture_directory_removed"] = false }
        let report: [String: Any] = ["checks": checks, "counts": counts, "permission_requests_performed": false,
                                     "native_calendar_mutations_performed": false, "real_google_requests_performed": false,
                                     "merchant_requests_performed": false, "real_credentials_accessed_by_probe": false,
                                     "private_contents_recorded": false, "passed": !checks.isEmpty && checks.values.allSatisfy { $0 }]
        do {
            try FileManager.default.createDirectory(at: output.deletingLastPathComponent(), withIntermediateDirectories: true)
            let data = try JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted, .sortedKeys])
            try data.write(to: output, options: .atomic)
        } catch {
            session.notice = "The scheduling isolation report could not be saved."
            session.showNotice = true
        }
    }
}
#endif
