import AppKit
import SwiftUI
import MorrowCore

@MainActor
final class CompanionWindows {
    private let session: ShellSession
    private var windows: [String: NSWindow] = [:]
    static let settingsScreens: [ScreenID] = [.general, .licenseSettings, .accounts, .calendarSettings, .routing, .linkRules, .shortcuts, .notifications, .appearance, .privacy, .diagnostics, .update]

    init(session: ShellSession) { self.session = session }

    func closeEditor() { windows["editor"]?.orderOut(nil) }

    func show(_ screen: ScreenID) {
        let settings = Self.settingsScreens.contains(screen)
        let key = settings ? "settings" : "editor"
        let window = window(for: key, title: settings ? "Morrow Settings" : "Morrow", size: NSSize(width: settings ? 780 : 650, height: settings ? 600 : 690))
        if settings {
            install(SettingsWindowView(initial: screen, session: session), in: window)
        } else {
            install(ShellSurface(screen: screen, session: session, companion: true), in: window)
        }
        present(window)
    }

    #if DEBUG
    func showGallery() {
        let window = window(for: "gallery", title: "Morrow Design Previews", size: NSSize(width: 940, height: 860))
        if window.contentViewController == nil {
            install(PreviewGalleryView(model: PreviewGalleryModel()), in: window)
        }
        present(window)
    }
    #endif

    private func install<Content: View>(_ content: Content, in window: NSWindow) {
        let frame = window.frame
        let hosting = NSHostingController(rootView: content)
        hosting.sizingOptions = []
        window.contentViewController = hosting
        window.setFrame(frame, display: false)
    }

    private func window(for key: String, title: String, size: NSSize) -> NSWindow {
        if let window = windows[key] { return window }
        let window = CompanionWindow(contentRect: CGRect(origin: .zero, size: size),
                                     styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
        window.title = title
        window.titlebarAppearsTransparent = true
        window.isReleasedWhenClosed = false
        window.minSize = NSSize(width: key == "gallery" ? 760 : key == "settings" ? 700 : 440, height: 420)
        window.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
        window.setAccessibilityIdentifier("window.\(key)")
        window.center()
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains("--ui-testing"), arguments.contains("--fixed-test-anchor"), let screen = window.screen {
            window.setFrameOrigin(NSPoint(x: screen.visibleFrame.minX + 12, y: window.frame.minY))
        }
        #endif
        windows[key] = window
        return window
    }

    private func present(_ window: NSWindow) {
        if let screen = window.screen ?? NSScreen.main {
            window.setFrame(PopoverGeometry.clampedFrame(window.frame, to: screen.visibleFrame), display: false)
        }
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
    }
}
