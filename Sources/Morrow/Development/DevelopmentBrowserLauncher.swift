#if DEBUG
import Foundation
import MorrowCore

@MainActor
final class DevelopmentBrowserLauncher: BrowserLaunching {
    func open(_ link: MeetingURL, route: BrowserRoute) async throws {
        guard link.canOpenInBrowser else { throw LinkOpeningError.unsafeURL }
        if ProcessInfo.processInfo.arguments.contains("--destination-missing"), route != .systemDefault { throw LinkOpeningError.unavailableDestination }
        if ProcessInfo.processInfo.arguments.contains("--opening-fails") { throw LinkOpeningError.failedToOpen }
    }
}
#endif
