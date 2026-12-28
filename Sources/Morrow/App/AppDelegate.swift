import AppKit
import EventKit
import CryptoKit
import MorrowCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var controller: MenuBarController?
    private var session: ShellSession?
    private var lifetime: Task<Void, Never>?
    private var wakeObserver: NSObjectProtocol?
    private var sleepObserver: NSObjectProtocol?
    private var changeObserver: NSObjectProtocol?
    private var clockObservers: [NSObjectProtocol] = []
    private var sessionObservers: [NSObjectProtocol] = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        var preview = false
        var directory: URL?
        var source: (any CalendarSource)?
        var preferences = UserDefaults.standard
        var controlledTest = false
        var providerControlledTest = false
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        preview = arguments.contains("--fixtures") || arguments.contains("--gallery")
        if let index = arguments.firstIndex(of: "--data-directory"), arguments.indices.contains(index + 1) {
            directory = URL(fileURLWithPath: arguments[index + 1], isDirectory: true)
            let suffix = SHA256.hash(data: Data(arguments[index + 1].utf8)).map { String(format: "%02x", $0) }.joined()
            preferences = UserDefaults(suiteName: "com.karthiknadar.clove.test." + suffix) ?? .standard
        }
        providerControlledTest = arguments.contains("--provider-test-backend") || arguments.contains("--google-test-backend")
        if arguments.contains("--local-test-backend") || arguments.contains("--google-test-backend") || arguments.contains("--phase09-test-backend") {
            controlledTest = true
            source = DevelopmentCalendarSource(denied: arguments.contains("--calendar-denied"), undetermined: arguments.contains("--calendar-undetermined"), failing: arguments.contains("--source-fails"))
        }
        if providerControlledTest { controlledTest = true }
        #endif
        let notifications: any MeetingNotificationClient
        let login: any LoginItemClient
        #if DEBUG
        if preview || controlledTest {
            notifications = ControlledMeetingNotificationClient(requestResult: arguments.contains("--attention-denied") ? .denied : .authorized)
            login = ControlledLoginItemClient()
        } else {
            notifications = NativeMeetingNotificationClient()
            login = NativeLoginItemClient()
        }
        #else
        notifications = NativeMeetingNotificationClient()
        login = NativeLoginItemClient()
        #endif
        let session = ShellSession(preview: preview, directory: directory, preferences: preferences, source: source, controlledTest: controlledTest,
                                   providerControlledTest: providerControlledTest, notificationClient: notifications, loginClient: login)
        self.session = session
        #if DEBUG
        if controlledTest && arguments.contains("--skip-onboarding") { session.hasCompletedOnboarding = true }
        #endif
        let controller = MenuBarController(session: session)
        self.controller = controller
        controller.install()
        session.updates.start()
        lifetime = Task { [weak session] in
            #if DEBUG
            if let index = arguments.firstIndex(of: "--license-storage-probe"), arguments.indices.contains(index + 1) {
                await NativeLicenseProbe.run(to: URL(fileURLWithPath: arguments[index + 1]))
                controller.shutdown(); exit(0)
            }
            #endif
            await session?.startLocalWorkspace()
            #if DEBUG
            if let index = arguments.firstIndex(of: "--phase09-live-meeting-probe"), arguments.indices.contains(index + 1), let session {
                await NativePhase09MeetingProbe.run(session: session, to: URL(fileURLWithPath: arguments[index + 1]))
                await session.attention?.stop(); session.local?.stop(); controller.shutdown(); exit(0)
            }
            if let index = arguments.firstIndex(of: "--phase09-native-probe"), arguments.indices.contains(index + 1), let session {
                await NativeAttentionAcceptanceProbe.run(session: session, to: URL(fileURLWithPath: arguments[index + 1]))
                await session.attention?.stop(); session.local?.stop(); controller.shutdown(); exit(0)
            }
            if arguments.contains("--google-test-backend"), let index = arguments.firstIndex(of: "--scheduled-alert-probe"),
               arguments.indices.contains(index + 1), directory != nil, let session {
                await ScheduledAlertProbe.run(session: session, to: URL(fileURLWithPath: arguments[index + 1]))
                await session.attention?.stop(); session.local?.stop(); controller.shutdown(); exit(0)
            }
            if arguments.contains("--phase09-test-backend"), let index = arguments.firstIndex(of: "--phase09-coordinator-probe"),
               arguments.indices.contains(index + 1), let session {
                await AttentionCoordinatorProbe.run(session: session, to: URL(fileURLWithPath: arguments[index + 1]))
                await session.attention?.stop(); session.local?.stop(); controller.shutdown(); exit(0)
            }
            if let index = arguments.firstIndex(of: "--phase08-permission-report"), arguments.indices.contains(index + 1), let session {
                NativePermissionProbe.writeReadOnlyReport(session: session, to: URL(fileURLWithPath: arguments[index + 1]))
                session.local?.stop(); controller.shutdown(); exit(0)
            }
            for (flag, kind) in [("--phase08-provider-probe", "google"), ("--phase08-calendar-probe", "calendar"), ("--phase08-reminders-probe", "reminders")] {
                if let index = arguments.firstIndex(of: flag), arguments.indices.contains(index + 1), let session {
                    let output = URL(fileURLWithPath: arguments[index + 1])
                    if kind == "google" { await NativeSchedulingAcceptanceProbe.google(session:session,to:output) }
                    else if kind == "calendar" { await NativeSchedulingAcceptanceProbe.appleCalendar(session:session,to:output) }
                    else { await NativeSchedulingAcceptanceProbe.reminders(session:session,to:output) }
                    session.local?.stop(); controller.shutdown(); exit(0)
                }
            }
            if arguments.contains("--schedule") { session?.scheduling?.begin() }
            else if arguments.contains("--quick-add") { session?.request(.quickAdd) }
            else if arguments.contains("--show-popover") { controller.showPopover() }
            if let index = arguments.firstIndex(of: "--google-client-json"), arguments.indices.contains(index + 1) { await session?.providers?.importClient(from: URL(fileURLWithPath: arguments[index + 1])) }
            #endif
            #if DEBUG
            if let index = arguments.firstIndex(of: "--google-timeout-report"), arguments.indices.contains(index + 1), let session {
                await NativeGoogleTimeoutProbe.run(session: session, to: URL(fileURLWithPath: arguments[index + 1]))
                session.local?.stop(); controller.shutdown(); exit(0)
            }
            if let index = arguments.firstIndex(of: "--google-read-report"), arguments.indices.contains(index + 1), let session {
                await NativeReadAcceptanceProbe.run(session: session, to: URL(fileURLWithPath: arguments[index + 1]))
                session.local?.stop(); controller.shutdown(); exit(0)
            }
            if let index = arguments.firstIndex(of: "--browser-route-probe"), arguments.indices.contains(index + 2) {
                await NativeMeetingProbe.openBrowserRoute(arguments[index + 1], to: URL(fileURLWithPath: arguments[index + 2]))
                session?.local?.stop(); controller.shutdown(); exit(0)
            }
            if let index = arguments.firstIndex(of: "--meeting-probe"), arguments.indices.contains(index + 1) {
                await NativeMeetingProbe.run(session: session!, to: URL(fileURLWithPath: arguments[index + 1]))
                session?.local?.stop(); controller.shutdown(); exit(0)
            }
            if let index = arguments.firstIndex(of: "--provider-probe"), arguments.indices.contains(index + 1) {
                await NativeProviderProbe.run(to: URL(fileURLWithPath: arguments[index + 1]))
                session?.local?.stop(); controller.shutdown(); exit(0)
            }
            if let session, let index = arguments.firstIndex(of: "--eventkit-report"), arguments.indices.contains(index + 1) {
                await session.local?.refreshAndWait()
                let written = NativeEventKitProbe.writeReadOnlyReport(session: session, to: URL(fileURLWithPath: arguments[index + 1]))
                await session.attention?.stop()
                session.providers?.stop()
                session.local?.stop()
                controller.shutdown()
                exit(written ? EXIT_SUCCESS : EXIT_FAILURE)
            }
            #endif
            while !Task.isCancelled {
                do { try await Task.sleep(for: .seconds(60)) } catch { break }
                session?.google?.requestRefresh()
                await session?.reminders?.refreshPermission()
                await session?.license?.refreshIfDue()
                session?.local?.requestRefresh()
            }
        }
        wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak session] _ in
            MainActor.assumeIsolated {
                session?.attention?.wake()
                session?.google?.requestRefresh(force: true)
                session?.meetings?.refreshOptions()
                session?.local?.requestRefresh()
                Task { [weak session] in
                    await session?.reminders?.refreshPermission()
                    await session?.license?.refreshIfDue()
                }
            }
        }
        sleepObserver = NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.willSleepNotification, object: nil, queue: .main) { [weak session] _ in
            MainActor.assumeIsolated { session?.attention?.suspend(); session?.shortcuts?.cancelRecording(); Task { _ = await session?.flushDrafts() } }
        }
        changeObserver = NotificationCenter.default.addObserver(forName: .EKEventStoreChanged, object: nil, queue: .main) { [weak session] _ in
            Task { @MainActor [weak session] in
                session?.local?.requestRefresh()
                await session?.reminders?.refreshPermission()
            }
        }
        for name in [NSNotification.Name.NSSystemClockDidChange, .NSSystemTimeZoneDidChange] {
            clockObservers.append(NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak session] _ in
                MainActor.assumeIsolated { session?.attention?.inputsChanged(); session?.local?.requestRefresh() }
            })
        }
        sessionObservers.append(NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.sessionDidResignActiveNotification,
                                                                                  object: nil, queue: .main) { [weak session] _ in
            MainActor.assumeIsolated { session?.attention?.suspend() }
        })
        sessionObservers.append(NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.sessionDidBecomeActiveNotification,
                                                                                  object: nil, queue: .main) { [weak session] _ in
            MainActor.assumeIsolated { session?.attention?.wake() }
        })
        #if DEBUG
        if arguments.contains("--large-text") { session.textScale = 1.35 }
        if preview, arguments.contains("--long-titles") {
            session.agendaState = .ready(DevelopmentFixtures.longTitleEvents)
            session.rooms = DevelopmentFixtures.longTitleRooms
        }
        if let index = arguments.firstIndex(of: "--appearance"), arguments.indices.contains(index + 1) {
            session.appearance = AppAppearance(rawValue: arguments[index + 1]) ?? .system
        }
        if arguments.contains("--reminders") { session.request(.reminders) }
        else if arguments.contains("--google-create") { session.google?.begin() }
        else if arguments.contains("--google-event-create") { session.google?.begin(event: true) }
        else if arguments.contains("--license-setup") { session.request(.purchase) }
        else if arguments.contains("--license-settings") { session.request(.licenseSettings) }
        else if arguments.contains("--routing-settings") { session.request(.routing) }
        else if arguments.contains("--shortcut-settings") { session.request(.shortcuts) }
        else if arguments.contains("--provider-setup") { session.request(.providerPicker) }
        else if arguments.contains("--provider-accounts") { session.request(.accounts) }
        else if arguments.contains("--connect-calendar") { session.request(.permission) }
        else if arguments.contains("--room-editor") { session.request(.roomEditor) }
        else if arguments.contains("--gallery") { controller.showGallery() }
        #endif
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        controller?.applicationBecameActive(); session?.local?.requestRefresh(); session?.google?.requestRefresh()
        Task { [weak session] in
            await session?.reminders?.refreshPermission()
            await session?.license?.refreshIfDue()
            await session?.attention?.refreshStatus()
        }
    }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag { controller?.showPopover(reset: false) }
        return true
    }
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        Task { [weak self] in
            let saved = await self?.session?.flushDrafts() ?? true
            await self?.session?.license?.finishPendingOperation()
            await self?.session?.google?.finishPendingOperation()
            if saved { await self?.session?.attention?.stop() }
            if !saved { self?.controller?.showPopover() }
            sender.reply(toApplicationShouldTerminate: saved)
        }
        return .terminateLater
    }
    func applicationWillTerminate(_ notification: Notification) {
        lifetime?.cancel(); session?.providers?.stop(); session?.local?.stop()
        if let wakeObserver { NSWorkspace.shared.notificationCenter.removeObserver(wakeObserver) }
        if let sleepObserver { NSWorkspace.shared.notificationCenter.removeObserver(sleepObserver) }
        if let changeObserver { NotificationCenter.default.removeObserver(changeObserver) }
        for observer in clockObservers { NotificationCenter.default.removeObserver(observer) }
        for observer in sessionObservers { NSWorkspace.shared.notificationCenter.removeObserver(observer) }
        clockObservers = []; sessionObservers = []
        controller?.shutdown()
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
}
