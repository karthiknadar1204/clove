import Foundation
import Testing
@testable import MorrowCore

struct GoogleDesktopProductionTests {
    @Test func onlyProductionDesktopMetadataReachesTheSignedBundle() throws {
        let root = (0..<6).reduce(URL(fileURLWithPath: #filePath)) { url, _ in url.deletingLastPathComponent() }
        let work = root.appendingPathComponent("build/phase10/\(UUID().uuidString)")
        let input = work.appendingPathComponent("build/phase10/google-production-client.json")
        let output = work.appendingPathComponent("Resources/GoogleDesktop.json")
        let files = FileManager.default
        try files.createDirectory(at: input.deletingLastPathComponent(), withIntermediateDirectories: true)
        defer { try? files.removeItem(at: work) }

        func prepare(_ action: String) throws -> Int32 {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/xcrun")
            process.arguments = ["--sdk", "macosx", "swift", root.appendingPathComponent("scripts/prepare_google_desktop.swift").path]
            process.environment = ["SRCROOT": work.path, "SCRIPT_OUTPUT_FILE_0": output.path, "ACTION": action]
            let pipe = Pipe()
            process.standardOutput = pipe
            process.standardError = pipe
            try process.run()
            let log = pipe.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            #expect(!String(decoding: log, as: UTF8.self).contains("public-desktop-value"))
            return process.terminationStatus
        }

        let desktop = """
        {"installed":{"project_id":"meetmorrow-prod-1204","client_id":"123-example.apps.googleusercontent.com",
        "client_secret":"public-desktop-value","auth_uri":"https://accounts.google.com/o/oauth2/auth",
        "token_uri":"https://oauth2.googleapis.com/token","redirect_uris":["http://localhost"],"extra":"discard"}}
        """
        try Data(desktop.utf8).write(to: input)
        #expect(try prepare("install") == 0)
        let data = try Data(contentsOf: output)
        #expect(!String(decoding: data, as: UTF8.self).contains("discard"))
        let parsed = try GoogleDesktopConfiguration.parse(data)
        #expect(parsed.clientID == "123-example.apps.googleusercontent.com")
        #expect(parsed.clientSecret == "public-desktop-value")
        try files.removeItem(at: input)
        #expect(try prepare("build") == 0)
        #expect(!files.fileExists(atPath: output.path))
        #expect(try prepare("install") != 0)
        for (field, invalid) in [("installed", "web"), ("meetmorrow-prod-1204", "dev"), ("http://localhost", "https://example.com"),
                                 ("oauth2.googleapis.com", "example.test"), ("public-desktop-value", "")] {
            try Data(desktop.replacingOccurrences(of: field, with: invalid).utf8).write(to: input)
            #expect(try prepare("install") != 0)
            #expect(!files.fileExists(atPath: output.path))
        }
    }
}
