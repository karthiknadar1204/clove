import Foundation
import MorrowCore
import Observation
import Sparkle

@MainActor
@Observable
final class UpdateController: NSObject, @MainActor SPUUpdaterDelegate, @MainActor SPUStandardUserDriverDelegate {
    private let feed = UpdateFeed(configuration: Bundle.main.infoDictionary?["SUFeedURL"] as? String)
    private var controller: SPUStandardUpdaterController?
    private(set) var pendingVersion: String?
    private(set) var unavailableReason: String?
    private(set) var recoveryMessage: String?

    var updater: SPUUpdater? { controller?.updater }

    func start() {
        guard controller == nil else { return }
        switch feed {
        case .paused:
            unavailableReason = "Public downloads are on hold. This private preview won’t check for updates."
            return
        case .invalid:
            unavailableReason = "The update address is invalid. Contact Morrow support for a verified copy."
            return
        case .local, .distribution:
            break
        }

        let driver = SPUStandardUpdaterController(startingUpdater: false, updaterDelegate: self, userDriverDelegate: self)
        do {
            try driver.updater.start()
            controller = driver
        } catch {
            unavailableReason = "Update checks couldn’t start. Reopen Morrow or contact support."
        }
    }

    func feedURLString(for updater: SPUUpdater) -> String? { feed.address }

    func updater(_ updater: SPUUpdater, didFindValidUpdate item: SUAppcastItem) {
        recoveryMessage = nil
    }

    func updater(_ updater: SPUUpdater, didFinishUpdateCycleFor updateCheck: SPUUpdateCheck, error: Error?) {
        recoveryMessage = error.flatMap { Self.recoveryMessage(for: $0 as NSError) }
    }

    private static func recoveryMessage(for error: NSError) -> String? {
        guard error.domain == SUSparkleErrorDomain as String, let code = Int32(exactly: error.code),
              let failure = SUError(rawValue: code) else {
            return "The update didn’t finish. Try again or contact support."
        }
        switch failure {
        case .noUpdateError, .installationCanceledError, .installationAuthorizeLaterError:
            return nil
        case .appcastParseError, .validationError, .signatureError, .downgradeError:
            return "Morrow couldn’t verify the update. Keep using this version and check again later."
        case .downloadError, .appcastError:
            return "The download was interrupted. Check your connection and try again."
        case .runningFromDiskImageError, .runningTranslocated, .installationWriteNoPermissionError:
            return "Move Morrow to Applications, reopen it and check again."
        default:
            return "The update didn’t finish. Try again or contact support."
        }
    }

    var supportsGentleScheduledUpdateReminders: Bool { true }

    func standardUserDriverShouldHandleShowingScheduledUpdate(_ update: SUAppcastItem, andInImmediateFocus immediateFocus: Bool) -> Bool {
        false
    }

    func standardUserDriverWillHandleShowingUpdate(_ handleShowingUpdate: Bool, forUpdate update: SUAppcastItem, state: SPUUserUpdateState) {
        if !handleShowingUpdate { pendingVersion = update.displayVersionString }
    }

    func standardUserDriverDidReceiveUserAttention(forUpdate update: SUAppcastItem) {
        pendingVersion = nil
    }

    func standardUserDriverWillFinishUpdateSession() {
        pendingVersion = nil
    }
}
