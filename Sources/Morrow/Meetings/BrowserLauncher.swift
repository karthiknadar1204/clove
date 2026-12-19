import AppKit
import MorrowCore

@MainActor
final class BrowserLauncher: BrowserLaunching {
    func open(_ link: MeetingURL, route: BrowserRoute) async throws {
        guard link.canOpenInBrowser, route.isValid, let url = link.url else { throw LinkOpeningError.unsafeURL }
        switch route {
        case .systemDefault:
            guard let application = NSWorkspace.shared.urlForApplication(toOpen: url) else { throw LinkOpeningError.unavailableDestination }
            try await launch(url: url, application: application)
        case .application(let id):
            guard let application = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) else { throw LinkOpeningError.unavailableDestination }
            try await launch(url: url, application: application)
        case .chromeProfile(let directory):
            let profile = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/Google/Chrome").appendingPathComponent(directory)
            guard FileManager.default.fileExists(atPath: profile.path) else { throw LinkOpeningError.unavailableDestination }
            guard let application = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.google.Chrome") else { throw LinkOpeningError.unavailableDestination }
            let executable = application.appendingPathComponent("Contents/MacOS/Google Chrome")
            guard FileManager.default.isExecutableFile(atPath: executable.path) else { throw LinkOpeningError.unavailableDestination }
            let process = Process()
            process.executableURL = executable
            process.arguments = ["--profile-directory=" + directory, url.absoluteString]
            process.standardOutput = FileHandle.nullDevice; process.standardError = FileHandle.nullDevice
            do { try process.run() } catch { throw LinkOpeningError.failedToOpen }
        }
    }
    private func launch(url: URL, application: URL) async throws {
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = true
        do { _ = try await NSWorkspace.shared.open([url], withApplicationAt: application, configuration: configuration) }
        catch { throw LinkOpeningError.failedToOpen }
    }
}
