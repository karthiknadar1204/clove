import Foundation

struct LicenseGrant: Codable, Sendable {
    let key: LicenseKey
    let activation: LicenseActivation
    let configuration: LicenseConfiguration
    var lastSuccess: Date?
    var observed: LicenseClockSample

    mutating func recordFailedValidation(
        _ failure: LicenseFailure, previous: LicenseJournal.State,
        started: LicenseClockSample, finished: LicenseClockSample
    ) -> (state: LicenseJournal.State, failure: LicenseFailure) {
        if previous == .deactivating { return (.deactivating, .deactivationUnknown) }
        if previous == .invalid || failure == .invalidKey { return (.invalid, .invalidKey) }
        guard failure == .network else { return (.needsValidation, failure) }
        guard !started.hasRollback(since: observed), !finished.hasRollback(since: started),
              !finished.hasRollback(since: observed) else { return (.needsValidation, .clockRollback) }
        guard previous == .verified, let lastSuccess,
              started.wall >= lastSuccess, finished.wall >= lastSuccess,
              max(started.wall, finished.wall).timeIntervalSince(lastSuccess) < LicenseConfiguration.offlineGrace else {
            return (.needsValidation, .verificationRequired)
        }
        observed = finished
        return (.verified, .network)
    }
}
