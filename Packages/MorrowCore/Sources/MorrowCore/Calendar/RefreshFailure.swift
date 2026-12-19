public enum RefreshFailure: String, Codable, Sendable {
    case calendarReadFailed, permissionDenied, testFailure
}
