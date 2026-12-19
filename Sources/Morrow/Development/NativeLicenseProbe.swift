#if DEBUG
import Foundation
import MorrowCore

/// Probes the same data-protection Keychain implementation without a license key.
enum NativeLicenseProbe {
    static func run(to output: URL) async {
        let store = KeychainCredentialStore(service: "com.karthiknadar.clove.phase05.storage-probe")
        var report: [String: String] = ["storage": "native data-protection Keychain", "license_key_used": "false"]
        let reference = UUID().uuidString
        do {
            try await store.save(Data("nonsecret-storage-probe".utf8), reference: reference)
            report["round_trip"] = try await store.read(reference) == Data("nonsecret-storage-probe".utf8) ? "passed" : "failed"
            try await store.remove(reference)
        } catch {
            report["round_trip"] = "blocked"
            report["category"] = (error as? ProviderError ?? .storage).rawValue
        }
        if let data = try? JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted, .sortedKeys]) { try? data.write(to: output, options: .atomic) }
    }
}
#endif
