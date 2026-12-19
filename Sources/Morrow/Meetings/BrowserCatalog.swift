import AppKit
import MorrowCore

@MainActor
enum BrowserCatalog {
    static func options(includeProfiles: Bool = false) -> [BrowserOption] {
        var result = [BrowserOption(route: .systemDefault, name: "System default browser")]
        for (id, name) in [("com.apple.Safari", "Safari · current session"), ("com.google.Chrome", "Google Chrome")] {
            if NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) != nil { result.append(BrowserOption(route: .application(bundleID: id), name: name)) }
        }
        guard includeProfiles, NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.google.Chrome") != nil else { return result }
        let root = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/Google/Chrome")
        guard let data = try? Data(contentsOf: root.appendingPathComponent("Local State")),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let profile = json["profile"] as? [String: Any], let info = profile["info_cache"] as? [String: [String: Any]] else { return result }
        for directory in info.keys.sorted() where BrowserRoute.validChromeDirectory(directory) {
            guard FileManager.default.fileExists(atPath: root.appendingPathComponent(directory).path) else { continue }
            let name = info[directory]?["name"] as? String ?? directory
            result.append(BrowserOption(route: .chromeProfile(directory: directory), name: "Chrome · " + name))
        }
        return result
    }
}
