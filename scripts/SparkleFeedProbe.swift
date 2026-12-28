import AppKit
import CryptoKit
import Foundation
import Sparkle

@MainActor
final class FeedProbe: NSObject, SPUUpdaterDelegate {
    private var verified = false

    func updater(_ updater: SPUUpdater, didFinishLoading appcast: SUAppcast) {
        verified = appcast.signingValidationStatus == .succeeded
    }

    func updater(_ updater: SPUUpdater, didFindValidUpdate item: SUAppcastItem) {
        guard verified, item.versionString == "2" else { exit(3) }
        print("accepted")
        exit(0)
    }

    func updater(_ updater: SPUUpdater, didAbortWithError error: Error) {
        let failure = error as NSError
        guard failure.domain == SUSparkleErrorDomain, failure.code == SUError.appcastParseError.rawValue else { exit(4) }
        let details = failure.userInfo[NSUnderlyingErrorKey] as? NSError
        if details?.localizedDescription.contains("SURequireFeedBundleIdentifier") == true {
            print("wrong-bundle")
        } else if failure.localizedDescription.contains("improperly signed") {
            print("invalid-signature")
        } else {
            exit(6)
        }
        exit(0)
    }
}

if CommandLine.arguments.dropFirst().first == "--public-key" {
    let seed = FileHandle.standardInput.readDataToEndOfFile()
    let key = try Curve25519.Signing.PrivateKey(rawRepresentation: seed)
    print(key.publicKey.rawRepresentation.base64EncodedString())
    exit(0)
}
guard Bundle.main.bundleIdentifier?.hasPrefix("com.karthiknadar.clove.update-check-") == true,
      Bundle.main.bundleURL.lastPathComponent == "UpdateCheck.app" else { exit(7) }
let directory = Bundle.main.bundleURL.deletingLastPathComponent()
let state = directory.appendingPathComponent("probe-state")
let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String
let recovery = CommandLine.arguments.dropFirst().first == "--verify-recovery"
if recovery || version == "2" {
    guard version == (recovery ? "1" : "2") else { exit(8) }
    guard let saved = try? Data(contentsOf: state) else { exit(9) }
    let marker = recovery ? "recovered-state" : "restored-state"
    try saved.write(to: directory.appendingPathComponent(marker), options: .atomic)
    exit(0)
}
guard let address = Bundle.main.object(forInfoDictionaryKey: "SUFeedURL") as? String,
      let port = URL(string: address)?.port, (1024...65535).contains(port),
      address == "http://127.0.0.1:\(port)/appcast.xml" else { exit(7) }
if CommandLine.arguments.dropFirst().first == "--wait-for-update" {
    let application = NSApplication.shared
    application.setActivationPolicy(.prohibited)
    try Data(UUID().uuidString.utf8).write(to: state, options: .atomic)
    _ = Timer.scheduledTimer(withTimeInterval: 90, repeats: false) { _ in exit(10) }
    application.run()
    exit(0)
}
let probe = FeedProbe()
let controller = SPUStandardUpdaterController(startingUpdater: false, updaterDelegate: probe, userDriverDelegate: nil)
try controller.updater.start()
controller.updater.checkForUpdateInformation()
RunLoop.main.run(until: Date().addingTimeInterval(15))
exit(5)
