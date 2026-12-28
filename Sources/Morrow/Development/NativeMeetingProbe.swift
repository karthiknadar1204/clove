#if DEBUG
import AppKit
import Carbon
import MorrowCore

@MainActor
enum NativeMeetingProbe {
    static func openBrowserRoute(_ selection: String, to output: URL) async {
        do {
            let route: BrowserRoute
            switch selection {
            case "safari": route = .application(bundleID: "com.apple.Safari")
            case "chrome": route = .application(bundleID: "com.google.Chrome")
            case "system": route = .systemDefault
            case "profile":
                guard let profile = BrowserCatalog.options(includeProfiles: true).first(where: { if case .chromeProfile = $0.route { true } else { false } }) else { throw LinkOpeningError.unavailableDestination }
                route = profile.route
            default: throw LinkOpeningError.unsafeURL
            }
            let link = try MeetingURL("https://meet.google.com/abc-mnop-xyz")
            try await BrowserLauncher().open(link, route: route)
            let report: [String: Any] = ["probe": "phase04-browser", "selection": selection, "os_request_accepted": true, "url": link.value, "joined": false]
            try JSONSerialization.data(withJSONObject: report, options: [.sortedKeys]).write(to: output, options: .atomic)
        } catch {
            let report: [String: Any] = ["probe": "phase04-browser", "selection": selection, "os_request_accepted": false, "error": (error as? LinkOpeningError)?.message ?? "Probe failed"]
            if let data = try? JSONSerialization.data(withJSONObject: report, options: [.sortedKeys]) { try? data.write(to: output, options: .atomic) }
        }
    }
    static func run(session: ShellSession, to output: URL) async {
        let suite = "com.karthiknadar.clove.hotkey-probe." + UUID().uuidString
        let preferences = UserDefaults(suiteName: suite)!
        let registry = GlobalShortcuts(preferences: preferences)
        var checks: [String: Bool] = [:]
        var invoked: [ShortcutAction] = []
        registry.onInvoke = { invoked.append($0) }
        registry.install()
        let first = ShortcutChord(keyCode: UInt32(kVK_F18), modifiers: [.control, .option, .command], keyLabel: "F18")
        let previous = ShortcutChord(keyCode: UInt32(kVK_F19), modifiers: [.control, .option, .command], keyLabel: "F19")
        do {
            try registry.register(first, for: .openMenu)
            try registry.register(previous, for: .nextMeet)
            checks["native_hotkey_registration"] = registry.bindings.count == 2
            do { try registry.register(first, for: .nextMeet); checks["native_conflict_rejected"] = false }
            catch { checks["native_conflict_rejected"] = true }
            checks["previous_binding_retained"] = registry.bindings[.nextMeet] == previous && registry.bindings[.openMenu] == first
            checks["registered_carbon_handler_dispatch"] = registry.dispatchRegisteredEventForProbe(.openMenu) && registry.dispatchRegisteredEventForProbe(.nextMeet) && invoked == [.openMenu, .nextMeet]
            registry.stop()
            let restored = GlobalShortcuts(preferences: preferences)
            restored.onInvoke = { invoked.append($0) }
            restored.install()
            checks["bindings_restored_after_registry_restart"] = restored.bindings[.openMenu] == first && restored.bindings[.nextMeet] == previous
            checks["restored_carbon_handler_dispatch"] = restored.dispatchRegisteredEventForProbe(.nextMeet) && invoked.last == .nextMeet
            restored.stop()
        } catch { checks["native_hotkey_registration"] = false }
        registry.stop(); UserDefaults.standard.removePersistentDomain(forName: suite)
        let launcher = BrowserLauncher()
        do { try await launcher.open(MeetingURL("http://example.com"), route: .systemDefault); checks["native_launcher_blocks_http"] = false }
        catch LinkOpeningError.unsafeURL { checks["native_launcher_blocks_http"] = true }
        catch { checks["native_launcher_blocks_http"] = false }
        do { try await launcher.open(MeetingURL("https://meet.google.com/abc-mnop-xyz"), route: .chromeProfile(directory: "Profile 99999")); checks["missing_profile_requires_fallback"] = false }
        catch LinkOpeningError.unavailableDestination { checks["missing_profile_requires_fallback"] = true }
        catch { checks["missing_profile_requires_fallback"] = false }
        session.model.meetingDraft.title = "Native wake probe draft"
        let draft = session.model.meetingDraft
        await session.local?.waitForCurrentRefresh()
        for (name, suspend, resume) in [
            ("wake_notification", NSWorkspace.willSleepNotification, NSWorkspace.didWakeNotification),
            ("session_resume", NSWorkspace.sessionDidResignActiveNotification, NSWorkspace.sessionDidBecomeActiveNotification)
        ] {
            NSWorkspace.shared.notificationCenter.post(name: suspend, object: nil)
            let resumedAt = Date()
            NSWorkspace.shared.notificationCenter.post(name: resume, object: nil)
            await session.local?.waitForCurrentRefresh()
            checks[name + "_preserves_draft"] = session.model.meetingDraft == draft
            checks[name + "_refreshes_calendar"] = (session.local?.lastRefreshCompleted ?? .distantPast) >= resumedAt
        }
        let flushed = await session.flushDrafts()
        let persisted = try? await session.local?.store?.meetingDraft()
        checks["wake_draft_persisted"] = flushed && persisted?.title == draft.title
        do {
            let data: [String: Any] = ["probe": "phase04-native", "checks": checks, "all_passed": checks.values.allSatisfy { $0 }, "physical_sleep_tested": false, "private_contents_recorded": false, "installed_browser_destinations": BrowserCatalog.options().count]
            try JSONSerialization.data(withJSONObject: data, options: [.prettyPrinted, .sortedKeys]).write(to: output, options: .atomic)
        } catch { }
    }
}
#endif
