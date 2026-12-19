public enum CalendarPermission: String, Codable, Sendable {
    case notDetermined, fullAccess, denied, restricted, writeOnly
    public var canRead: Bool { self == .fullAccess }
}
