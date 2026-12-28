import AppKit
import SwiftUI
import MorrowCore
#if DEBUG
import EventKit
#endif

@MainActor
final class MenuBarController: NSObject, NSPopoverDelegate {
    private let session: ShellSession
    private let popover = NSPopover()
    private var measuredContent: (screen: ScreenID, height: CGFloat)?
    private var statusItem: NSStatusItem?
    private var keyMonitor: Any?
    private var outsideMonitor: Any?
    private var localMouseMonitor: Any?
    private var screenObserver: NSObjectProtocol?
    private var startupObserver: NSObjectProtocol?
    private var pendingPresentation = false
    private var prefersPopoverFocus = false
    #if DEBUG
    private var presentationObserver: NSObjectProtocol?
    private var navigationHeights: [CGFloat] = []
    private var lastRequestedScreen = "none"
    private var developmentProbeRunning = false
    private var testAnchorPanel: NSPanel?

    private func installTestAnchor() {
        let arguments = ProcessInfo.processInfo.arguments
        guard arguments.contains("--ui-testing"), arguments.contains("--fixed-test-anchor"),
              let frame = NSScreen.main?.visibleFrame else { return }
        let rect = NSRect(x: frame.maxX - 232, y: frame.maxY - 24, width: 24, height: 24)
        let panel = NSPanel(contentRect: rect, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.contentView = NSImageView(image: NSApp.applicationIconImage)
        panel.level = .statusBar
        panel.hidesOnDeactivate = false
        panel.orderFrontRegardless()
        testAnchorPanel = panel
    }
    #endif
    private let companions: CompanionWindows
    private var fullScreenReminder: AttentionFullScreenController?

    init(session: ShellSession) {
        self.session = session
        companions = CompanionWindows(session: session)
        super.init()
        session.onRequest = { [weak self] screen in self?.navigate(to: screen) }
        session.onSettingsRequest = { [weak self] screen in self?.showCompanion(screen) }
        session.onContentHeight = { [weak self] screen, height in
            guard let self, self.session.model.screen == screen, height > 0 else { return }
            measuredContent = (screen, height.rounded(.up))
            DispatchQueue.main.async { [weak self] in
                guard let self, self.popover.isShown, self.session.model.screen == screen else { return }
                self.resizePopover()
            }
        }
        session.onClose = { [weak self] in self?.dismiss(.explicitClose) }
        session.onPinChange = { [weak self] in self?.updatePinBehavior() }
        session.onAppearanceChange = { appearance in
            NSApp.appearance = switch appearance {
            case .system: nil
            case .light: NSAppearance(named: .aqua)
            case .dark: NSAppearance(named: .darkAqua)
            }
        }
        if let attention = session.attention {
            let reminder = AttentionFullScreenController(session: session, workspace: attention)
            fullScreenReminder = reminder
            attention.onFullScreen = { [weak self, weak reminder] in
                self?.prefersPopoverFocus = false
                self?.popover.performClose(nil)
                reminder?.present()
            }
            attention.onCloseFullScreen = { [weak reminder] in reminder?.close() }
        }
    }

    func install() {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--presentation-report") {
            presentationObserver = NotificationCenter.default.addObserver(forName: NSApplication.didUpdateNotification, object: NSApp, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.writePresentationReport() }
            }
        }
        #endif
        installMainMenu()
        session.shortcuts?.onInvoke = { [weak self] action in
            guard let self else { return }
            if action == .openMenu { self.showPopover() }
            else if let event = self.session.local?.nextCall { self.session.openMeeting(event, meetOnly: true) }
            else { self.showPopover(); self.session.notice = "There is no upcoming Google Meet in your selected calendars."; self.session.showNotice = true }
        }
        session.shortcuts?.install()
        session.onAppearanceChange?(session.appearance)
        session.onStatusChange = { [weak self] in self?.updateStatusSummary() }
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.autosaveName = "Morrow.status"
        if let button = item.button {
            button.image = NSImage(systemSymbolName: "circle.hexagongrid", accessibilityDescription: "Morrow")
            button.image?.isTemplate = true
            button.toolTip = session.isDevelopment ? "Morrow · Development preview" : "Morrow"
            button.target = self
            button.action = #selector(statusClicked)
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
            button.setAccessibilityLabel("Morrow")
            button.setAccessibilityIdentifier("morrow.status")
        }
        statusItem = item
        updatePinBehavior()
        updateStatusSummary()
        observeStatusItemLayout()
        popover.delegate = self
        popover.behavior = .applicationDefined
        let hosting = NSHostingController(rootView: PopoverRoot(session: session))
        hosting.sizingOptions = []
        popover.contentViewController = hosting
        #if DEBUG
        installTestAnchor()
        #endif
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, self.popover.isShown,
                  event.window === self.popover.contentViewController?.view.window,
                  event.keyCode == 53 else { return event }
            if self.session.picker.active != nil { self.session.picker.dismiss() }
            else { self.dismiss(.escape) }
            return nil
        }
        outsideMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            self?.dismiss(.outsideClick)
        }
        localMouseMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] event in
            if let self, event.window !== self.statusItem?.button?.window,
               event.window !== self.popover.contentViewController?.view.window {
                self.dismiss(.outsideClick)
            }
            return event
        }
        screenObserver = NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification,
                                                                 object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.updateStatusSummary() }
        }
    }

    @objc private func statusClicked() {
        if NSApp.currentEvent?.type == .rightMouseUp { showContextMenu(); return }
        if popover.isShown { dismiss(.statusItemClick) }
        else { showPopover() }
    }

    func showPopover(reset: Bool = true) {
        prefersPopoverFocus = true
        if reset { session.model.openAgenda(); session.model.screen = session.allowedScreen(session.model.screen) }
        if popover.isShown {
            if session.local == nil { resizePopover() }
            guard let window = popover.contentViewController?.view.window, !window.isKeyWindow else { return }
            window.makeKeyAndOrderFront(nil)
            NSApp.activate()
            return
        }
        #if DEBUG
        let anchor = testAnchorPanel?.contentView ?? statusItem?.button
        #else
        let anchor = statusItem?.button
        #endif
        guard let anchor else { return }
        guard !anchor.visibleRect.isEmpty else {
            pendingPresentation = true
            observeStatusItemLayout()
            return
        }
        pendingPresentation = false
        resizePopover()
        popover.animates = !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--ui-testing") { popover.animates = false }
        #endif
        popover.show(relativeTo: anchor.bounds, of: anchor, preferredEdge: .minY)
        popover.contentViewController?.view.window?.makeKeyAndOrderFront(nil)
        NSApp.activate()
    }

    func popoverDidShow(_ notification: Notification) {
        resizePopover()
    }

    private func finishStatusItemLayout() {
        guard let button = statusItem?.button, !button.visibleRect.isEmpty else { return }
        if let startupObserver { NotificationCenter.default.removeObserver(startupObserver) }
        startupObserver = nil
        updatePinBehavior()
        updateStatusSummary()
        if pendingPresentation { showPopover(reset: false) }
    }

    private func observeStatusItemLayout() {
        guard startupObserver == nil else { return }
        startupObserver = NotificationCenter.default.addObserver(forName: NSApplication.didUpdateNotification,
                                                                 object: NSApp, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.finishStatusItemLayout() }
        }
        DispatchQueue.main.async { [weak self] in self?.finishStatusItemLayout() }
    }

    func applicationBecameActive() {
        guard prefersPopoverFocus, popover.isShown else { return }
        popover.contentViewController?.view.window?.makeKeyAndOrderFront(nil)
    }

    private static let quickScreens: Set<ScreenID> = [.today, .month, .tomorrow, .rooms, .roomEditor, .event, .readOnly, .noLink, .allDay,
        .search, .searchEmpty, .welcome, .source, .permission, .permissionDenied, .calendarPick, .ready, .hiddenEvents,
        .schedule, .quickAdd, .editing, .conflict, .timezones, .recurrence, .review, .saved, .savedDetails, .series, .delete, .partial, .writeError, .reminders, .newReminder, .reminderPermission, .instant, .providerPicker, .auth, .accounts, .reconnect, .disconnect, .opening, .linkChoices, .shortcutConflict,
        .purchase, .checkoutPending, .checkoutCanceled, .checkoutFailed, .licenseEntry, .licenseActivating, .licenseInvalid, .licenseActive, .restoreLicense, .deviceLimit, .licenseDeactivate, .offlineLicense, .licenseRecheckRequired, .licenseRevoked, .generating, .created, .creationError,
        .reminder, .fullAlert, .active, .notificationBlocked, .autoOpen, .privateAlert]

    private func navigate(to proposed: ScreenID) {
        session.picker.dismiss()
        let screen = session.allowedScreen(proposed)
        #if DEBUG
        lastRequestedScreen = screen.rawValue
        if presentationObserver != nil { navigationHeights = [popover.contentSize.height] }
        #endif
        if session.local != nil, Self.quickScreens.contains(screen) {
            companions.closeEditor()
            session.model.screen = screen
            showPopover(reset: false)
            return
        }
        switch screen {
        case .today, .month, .rooms:
            companions.closeEditor()
            session.model.screen = screen
            showPopover(reset: false)
        default:
            showCompanion(screen)
        }
    }

    private func showCompanion(_ screen: ScreenID) {
        if popover.isShown { dismiss(.outsideClick) }
        prefersPopoverFocus = false
        companions.show(screen)
    }

    private func dismiss(_ reason: DismissalReason) {
        guard session.model.popoverPolicy.shouldDismiss(for: reason) else { return }
        session.picker.dismiss()
        prefersPopoverFocus = false
        popover.performClose(nil)
    }

    private func updateStatusSummary() {
        guard let button = statusItem?.button else { return }
        if popover.isShown { resizePopover() }
        if let attention = session.attention {
            let next = session.license?.canUseApp == true || session.isDevelopment ? attention.next : nil
            let privateTitles = session.privateTitles || attention.previewPrivateTitles
            let title = next.map { privateTitles ? "Meeting" : $0.title } ?? "No upcoming call"
            let countdown = next.map { event in
                let destination = event.start > attention.now ? event.start : event.end
                let minutes = max(0, Int(ceil(destination.timeIntervalSince(attention.now) / 60)))
                if minutes == 0 { return "Now" }
                if minutes >= 60 { return "\(minutes / 60)h \(minutes % 60)m" }
                return "\(minutes)m"
            } ?? ""
            let compact: String
            switch attention.statusMode {
            case .iconOnly: compact = ""
            case .countdown: compact = countdown
            case .nextMeeting:
                compact = next == nil ? "" : statusTitle(title, countdown: countdown, button: button)
            }
            button.title = compact.isEmpty ? "" : " " + compact
            statusItem?.length = compact.isEmpty ? NSStatusItem.squareLength : NSStatusItem.variableLength
            button.toolTip = "Morrow · " + title + (countdown.isEmpty ? "" : " · " + countdown)
            let state = next.map { $0.start > attention.now ? "Starts in " : "Scheduled time remaining: " } ?? ""
            button.setAccessibilityLabel("Morrow. " + title + (countdown.isEmpty ? "" : ". " + state + countdown))
            return
        }
        guard let workspace = session.local else { return }
        let next = session.license?.canUseApp == true ? workspace.nextCall : nil
        let time = next?.primary.span.start?.formatted(date: .omitted, time: .shortened) ?? ""
        button.title = time.isEmpty ? "" : " " + time
        statusItem?.length = time.isEmpty ? NSStatusItem.squareLength : NSStatusItem.variableLength
        let name = session.privateTitles ? "Your next meeting" : next?.primary.title ?? "No upcoming call"
        button.toolTip = "Morrow · " + name + (time.isEmpty ? "" : " · " + time)
        button.setAccessibilityLabel("Morrow. " + (next == nil ? "No upcoming call" : "Next meeting at " + time))
    }

    private func statusTitle(_ title: String, countdown: String, button: NSStatusBarButton) -> String {
        let suffix = " · " + countdown
        var available: CGFloat = 116
        if let window = button.window, let area = window.screen?.auxiliaryTopRightArea, !area.isEmpty {
            let iconAndSpacing = NSStatusBar.system.thickness + 16
            available = min(available, window.frame.maxX - area.minX - iconAndSpacing)
        }
        let font = button.font ?? NSFont.menuBarFont(ofSize: 0)
        func fits(_ text: String) -> Bool {
            (" " + text as NSString).size(withAttributes: [.font: font]).width <= available
        }
        var prefix = String(title.prefix(22))
        if prefix == title && fits(title + suffix) { return title + suffix }
        while prefix.count > 3 {
            prefix.removeLast()
            let shortened = prefix + "…" + suffix
            if fits(shortened) { return shortened }
        }
        return fits(countdown) ? countdown : ""
    }

    private func updatePinBehavior() {
        statusItem?.button?.setAccessibilityValue(session.model.popoverPolicy.isPinned ? "Pinned" : "Unpinned")
    }

    private func resizePopover() {
        guard let screen = statusItem?.button?.window?.screen ?? NSScreen.main else { return }
        let current = session.model.screen
        let limit: CGFloat = current == .month || current == .tomorrow ? 727 : 697
        let measured = measuredContent?.screen == current ? measuredContent?.height : nil
        if session.local != nil, popover.isShown, measured == nil { return }
        let height = session.local == nil ? (current == .rooms ? 640 : limit) : min(limit, measured ?? limit)
        let size = PopoverGeometry.size(available: screen.visibleFrame.size, preferredHeight: height)
        guard popover.contentSize != size else { return }
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0
            popover.contentSize = size
        }
        #if DEBUG
        if presentationObserver != nil, navigationHeights.last != popover.contentSize.height {
            navigationHeights.append(popover.contentSize.height)
        }
        #endif
    }

    private func showContextMenu() {
        let menu = NSMenu()
        let open = menu.addItem(withTitle: "Open meetings", action: #selector(openAgenda), keyEquivalent: "1")
        open.target = self
        let settings = menu.addItem(withTitle: "Settings…", action: #selector(openSettings), keyEquivalent: ",")
        settings.target = self
        #if DEBUG
        let gallery = menu.addItem(withTitle: "Design previews…", action: #selector(showGallery), keyEquivalent: "p")
        gallery.keyEquivalentModifierMask = [.command, .shift]
        gallery.target = self
        #endif
        menu.addItem(.separator())
        let quit = menu.addItem(withTitle: "Quit Morrow", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        quit.target = NSApp
        if let button = statusItem?.button { menu.popUp(positioning: nil, at: .zero, in: button) }
    }

    private func installMainMenu() {
        let root = NSMenu()
        let application = NSMenu(title: "Morrow")
        let applicationItem = NSMenuItem()
        applicationItem.submenu = application
        root.addItem(applicationItem)
        let settings = application.addItem(withTitle: "Settings…", action: #selector(openSettings), keyEquivalent: ",")
        settings.target = self
        application.addItem(.separator())
        application.addItem(withTitle: "Quit Morrow", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")

        let file = NSMenu(title: "File")
        let fileItem = NSMenuItem(title: "File", action: nil, keyEquivalent: "")
        fileItem.submenu = file
        root.addItem(fileItem)
        let meeting = file.addItem(withTitle: "New meeting…", action: #selector(newMeeting), keyEquivalent: "n")
        meeting.target = self
        meeting.keyEquivalentModifierMask = [.command, .shift]
        file.addItem(withTitle: "Close Window", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")

        let edit = NSMenu(title: "Edit")
        let editItem = NSMenuItem(title: "Edit", action: nil, keyEquivalent: "")
        editItem.submenu = edit
        root.addItem(editItem)
        edit.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        let find = edit.addItem(withTitle: "Find meetings and links…", action: #selector(openSearch), keyEquivalent: "f")
        find.target = self
        #if DEBUG
        if !session.isControlledTest && !session.isDevelopment {
            let development = NSMenu(title: "Development")
            let developmentItem = NSMenuItem(title: "Development", action: nil, keyEquivalent: "")
            developmentItem.submenu = development
            root.addItem(developmentItem)
            for (title, action) in [
                ("Write read-only permission report", #selector(writeNativePermissionReport)),
                ("Run disposable native Calendar tests", #selector(runNativeCalendarTests)),
                ("Run disposable native Reminders tests", #selector(runNativeRemindersTests)),
                ("Run disposable Google scheduling and guest tests", #selector(runNativeGoogleTests)),
                ("Check scheduling fixture isolation", #selector(runNativeSchedulingIsolationCheck)),
                ("Test disposable native meeting notification", #selector(runNativeAttentionTests)),
                ("Test login registration and restore it", #selector(runNativeLoginCycle))
            ] {
                development.addItem(withTitle: title, action: action, keyEquivalent: "").target = self
            }
        }
        #endif
        NSApp.mainMenu = root
    }

    @objc private func openAgenda() { showPopover() }
    @objc private func openSettings() { navigate(to: .general) }
    @objc private func openSearch() { navigate(to: .search) }
    @objc private func newMeeting() {
        if let scheduling = session.scheduling { scheduling.begin() }
        else { navigate(to: .schedule) }
    }

    #if DEBUG
    @objc func showGallery() { companions.showGallery() }

    private var canRunNativeProbe: Bool {
        !developmentProbeRunning && !session.isControlledTest && !session.isDevelopment && session.license?.canUseApp == true &&
        session.license?.fixture == false && session.license?.unlockedFixture == false
    }

    private var probeGuest: String? {
        session.providers?.connections.first {
            $0.isActive && GoogleScopes.permitsRead($0.scopes) && !$0.scopes.contains(GoogleScopes.ownedEvents)
        }?.email
    }

    private func probeOutput(_ name: String) -> URL? {
        let checkout = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let directory = checkout.appendingPathComponent("build/phase08", isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            return directory.appendingPathComponent(name)
        } catch {
            session.notice = "The native test report directory could not be created."
            session.showNotice = true
            return nil
        }
    }

    @objc private func writeNativePermissionReport() {
        guard canRunNativeProbe, let output = probeOutput("native-permissions-ui.json") else { return }
        NativePermissionProbe.writeReadOnlyReport(session: session, to: output)
        session.notice = "Read-only permission report saved in build/phase08."
        session.showNotice = true
    }

    @objc private func runNativeAttentionTests() {
        guard canRunNativeProbe, let output = attentionProbeOutput("native-notifications.json") else { return }
        developmentProbeRunning = true
        Task { [weak self] in
            guard let self else { return }
            defer { developmentProbeRunning = false }
            await NativeAttentionAcceptanceProbe.run(session: session, to: output)
            session.notice = "Native notification check finished. The redacted report is in build/phase09."
            session.showNotice = true
        }
    }

    @objc private func runNativeLoginCycle() {
        guard canRunNativeProbe, let output = attentionProbeOutput("native-login-cycle.json") else { return }
        developmentProbeRunning = true
        Task { [weak self] in
            guard let self else { return }
            defer { developmentProbeRunning = false }
            await NativeAttentionAcceptanceProbe.runLoginCycle(session: session, to: output)
            session.notice = "Login registration check finished. The redacted report is in build/phase09."
            session.showNotice = true
        }
    }

    private func attentionProbeOutput(_ name: String) -> URL? {
        let checkout = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let directory = checkout.appendingPathComponent("build/phase09", isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            return directory.appendingPathComponent(name)
        } catch {
            session.notice = "The native test report directory could not be created."
            session.showNotice = true
            return nil
        }
    }

    @objc private func runNativeCalendarTests() {
        guard canRunNativeProbe else { return }
        guard EKEventStore.authorizationStatus(for: .event) == .fullAccess else {
            session.request(.permission)
            return
        }
        guard let output = probeOutput("native-calendar-ui.json") else { return }
        developmentProbeRunning = true
        Task { [weak self] in
            guard let self else { return }
            defer { developmentProbeRunning = false }
            await NativeSchedulingAcceptanceProbe.appleCalendar(session: session, to: output)
            session.local?.requestRefresh()
            session.notice = "Disposable native Calendar checks finished. Results are in build/phase08."
            session.showNotice = true
        }
    }

    @objc private func runNativeRemindersTests() {
        guard canRunNativeProbe else { return }
        guard EKEventStore.authorizationStatus(for: .reminder) == .fullAccess else {
            session.request(.reminderPermission)
            return
        }
        guard let output = probeOutput("native-reminders-ui-probe.json") else { return }
        developmentProbeRunning = true
        Task { [weak self] in
            guard let self else { return }
            defer { developmentProbeRunning = false }
            await NativeSchedulingAcceptanceProbe.reminders(session: session, to: output)
            await session.reminders?.start()
            session.notice = "Disposable native Reminders checks finished. Results are in build/phase08."
            session.showNotice = true
        }
    }

    @objc private func runNativeGoogleTests() {
        guard canRunNativeProbe, let guest = probeGuest,
              session.providers?.connections.contains(where: { $0.isActive && $0.scopes.contains(GoogleScopes.ownedEvents) }) == true,
              let output = probeOutput("native-google-ui.json") else { return }
        developmentProbeRunning = true
        Task { [weak self] in
            guard let self else { return }
            defer { developmentProbeRunning = false }
            await NativeSchedulingAcceptanceProbe.google(session: session, to: output, testGuest: guest)
            session.google?.requestRefresh()
            session.notice = "Disposable Google scheduling and guest checks finished. Results are in build/phase08."
            session.showNotice = true
        }
    }

    @objc private func runNativeSchedulingIsolationCheck() {
        guard canRunNativeProbe else { return }
        guard EKEventStore.authorizationStatus(for: .event) == .fullAccess else {
            session.request(.permission)
            return
        }
        guard let output = probeOutput("native-scheduling-isolation.json") else { return }
        developmentProbeRunning = true
        Task { [weak self] in
            guard let self else { return }
            defer { developmentProbeRunning = false }
            await NativeSchedulingIsolationProbe.run(session: session, to: output)
            session.notice = "Scheduling isolation check finished. Results are in build/phase08."
            session.showNotice = true
        }
    }
    #endif

    func shutdown() {
        fullScreenReminder?.close()
        #if DEBUG
        testAnchorPanel?.orderOut(nil)
        testAnchorPanel = nil
        if let presentationObserver { NotificationCenter.default.removeObserver(presentationObserver) }; presentationObserver = nil
        #endif
        session.shortcuts?.stop(); session.meetings?.stop()
        if let keyMonitor { NSEvent.removeMonitor(keyMonitor) }
        if let outsideMonitor { NSEvent.removeMonitor(outsideMonitor) }
        if let localMouseMonitor { NSEvent.removeMonitor(localMouseMonitor) }
        if let screenObserver { NotificationCenter.default.removeObserver(screenObserver) }
        if let startupObserver { NotificationCenter.default.removeObserver(startupObserver) }
        if let statusItem { NSStatusBar.system.removeStatusItem(statusItem) }
        keyMonitor = nil
        outsideMonitor = nil
        localMouseMonitor = nil
        screenObserver = nil
        startupObserver = nil
        pendingPresentation = false
        statusItem = nil
        popover.performClose(nil)
    }
    #if DEBUG
    private func writePresentationReport() {
        let args = ProcessInfo.processInfo.arguments
        guard let index = args.firstIndex(of: "--presentation-report"), args.indices.contains(index + 1) else { return }
        let report: [String: Any] = [
            "last_request": lastRequestedScreen,
            "screen": session.model.screen.rawValue,
            "navigation_heights": navigationHeights,
            "active": NSApp.isActive,
            "popover_shown": popover.isShown,
            "popover_visible": popover.contentViewController?.view.window?.isVisible ?? false,
            "key_is_popover": NSApp.keyWindow === popover.contentViewController?.view.window,
            "key_window_class": NSApp.keyWindow.map { String(describing: type(of: $0)) } ?? "none",
            "first_responder_class": NSApp.keyWindow?.firstResponder.map { String(describing: type(of: $0)) } ?? "none",
            "anchor_visible": !(statusItem?.button?.visibleRect.isEmpty ?? true)
        ]
        if let data = try? JSONSerialization.data(withJSONObject: report, options: [.sortedKeys]) {
            try? data.write(to: URL(fileURLWithPath: args[index + 1]), options: .atomic)
        }
    }
    #endif
}

#if DEBUG
extension MenuBarController: NSMenuItemValidation {
    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        switch menuItem.action {
        case #selector(writeNativePermissionReport), #selector(runNativeCalendarTests), #selector(runNativeRemindersTests), #selector(runNativeSchedulingIsolationCheck),
             #selector(runNativeAttentionTests), #selector(runNativeLoginCycle):
            return canRunNativeProbe
        case #selector(runNativeGoogleTests):
            return canRunNativeProbe && probeGuest != nil &&
                session.providers?.connections.contains(where: { $0.isActive && $0.scopes.contains(GoogleScopes.ownedEvents) }) == true
        default:
            return true
        }
    }
}
#endif
