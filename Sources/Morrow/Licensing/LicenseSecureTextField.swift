import AppKit

@MainActor
final class LicenseSecureTextField: NSSecureTextField {
    private var windowObserver: NSObjectProtocol?
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow(); stopObservingWindow()
        guard let window else { return }
        windowObserver = NotificationCenter.default.addObserver(forName: NSWindow.didBecomeKeyNotification, object: window, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.focusWhenVisible() }
        }
        DispatchQueue.main.async { [weak self] in self?.focusWhenVisible() }
    }
    private func focusWhenVisible() {
        guard let window, window.isKeyWindow, window.isVisible else { return }
        window.makeFirstResponder(self)
    }
    func stopObservingWindow() {
        if let windowObserver { NotificationCenter.default.removeObserver(windowObserver) }
        windowObserver = nil
    }
}
