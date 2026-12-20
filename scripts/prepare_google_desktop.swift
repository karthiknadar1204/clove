import Foundation

struct DesktopExport: Codable {
    let installed: Client

    struct Client: Codable {
        let client_id: String
        let client_secret: String
        let project_id: String
        let auth_uri: String
        let token_uri: String
        let redirect_uris: [String]

        var isProduction: Bool {
            project_id == "meetmorrow-prod-1204"
                && client_id.wholeMatch(of: #/[0-9]+-[a-zA-Z0-9_-]+\.apps\.googleusercontent\.com/#) != nil
                && !client_secret.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                && ["https://accounts.google.com/o/oauth2/auth", "https://accounts.google.com/o/oauth2/v2/auth"].contains(auth_uri)
                && token_uri == "https://oauth2.googleapis.com/token"
                && redirect_uris == ["http://localhost"]
        }
    }
}

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data("error: \(message)\n".utf8))
    exit(1)
}

let files = FileManager.default
let environment = ProcessInfo.processInfo.environment
guard let source = environment["SRCROOT"], let output = environment["SCRIPT_OUTPUT_FILE_0"],
      output.hasSuffix("/GoogleDesktop.json") else {
    fail("Missing Xcode configuration for Google Desktop.")
}
let input = URL(fileURLWithPath: source).appendingPathComponent("build/phase10/google-production-client.json")
let destination = URL(fileURLWithPath: output)
do {
    var isDirectory: ObjCBool = false
    if files.fileExists(atPath: output, isDirectory: &isDirectory) {
        guard !isDirectory.boolValue else { fail("Unexpected directory at the Google Desktop output path.") }
        try files.removeItem(at: destination)
    }
    guard files.fileExists(atPath: input.path) else {
        if environment["ACTION"] == "install" { fail("A production Google Desktop client is required to archive Morrow.") }
        print("warning: Google connections disabled in this local Release build. No production Desktop client supplied.")
        exit(0)
    }
    let data = try Data(contentsOf: input)
    guard data.count < 64_000,
          let object = try JSONSerialization.jsonObject(with: data) as? [String: Any], object.count == 1,
          let config = try? JSONDecoder().decode(DesktopExport.self, from: data), config.installed.isProduction else {
        fail("Expected the Morrow production Google Desktop client with a loopback redirect.")
    }
    try files.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
    try JSONEncoder().encode(config).write(to: destination, options: .atomic)
} catch {
    fail("Unable to prepare the production Google Desktop client.")
}
