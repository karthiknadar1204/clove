import AppKit
import MorrowCore
import SwiftUI

@MainActor
final class AttentionFullScreenController: NSObject, NSWindowDelegate {
    private let session: ShellSession
    private let workspace: AttentionWorkspace
    private var window: AttentionAlertWindow?
    private var keyMonitor: Any?
    private var screenObserver: NSObjectProtocol?

    init(session: ShellSession, workspace: AttentionWorkspace) {
        self.session = session; self.workspace = workspace
        super.init()
    }

    func present() {
        guard let screen = preferredScreen else { return }
        if let window {
            window.setFrame(screen.frame, display: true, animate: false)
            window.makeKeyAndOrderFront(nil)
            NSApp.activate()
            return
        }
        let window = AttentionAlertWindow(contentRect: screen.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.title = "Morrow reminder"
        window.identifier = NSUserInterfaceItemIdentifier("morrow.attention.full-screen")
        window.setAccessibilityLabel("Morrow reminder")
        window.isReleasedWhenClosed = false
        window.isMovable = false
        window.level = .floating
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        window.animationBehavior = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? .none : .alertPanel
        window.hasShadow = false
        window.delegate = self
        let content = NSHostingController(rootView: AttentionFullScreenView(session: session, workspace: workspace))
        content.sizingOptions = []
        window.contentViewController = content
        window.setFrame(screen.frame, display: false)
        self.window = window
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, event.window === self.window else { return event }
            switch event.keyCode {
            case 53: self.workspace.dismiss(); self.close(); return nil
            case 36, 76:
                if self.workspace.current?.isAllDay == true { self.workspace.showDetails() }
                else { self.workspace.join() }
                return nil
            default: return event
            }
        }
        screenObserver = NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification,
                                                                object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.updateScreen() }
        }
        window.makeKeyAndOrderFront(nil)
        NSApp.activate()
    }

    func close() {
        if let keyMonitor { NSEvent.removeMonitor(keyMonitor) }
        if let screenObserver { NotificationCenter.default.removeObserver(screenObserver) }
        keyMonitor = nil; screenObserver = nil
        window?.orderOut(nil); window?.close(); window = nil
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        workspace.dismiss()
        close()
        return false
    }

    private var preferredScreen: NSScreen? {
        NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? NSScreen.main ?? NSScreen.screens.first
    }

    private func updateScreen() {
        guard let window else { return }
        let existing = window.screen.flatMap { current in NSScreen.screens.first { $0 == current } }
        guard let screen = existing ?? preferredScreen else { close(); return }
        window.setFrame(screen.frame, display: true, animate: false)
    }
}

@MainActor
private final class AttentionAlertWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}
