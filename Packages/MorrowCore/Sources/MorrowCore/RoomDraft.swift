public struct RoomDraft: Equatable, Codable, Sendable {
    public var localID: String?
    public var hostLabel = ""
    public var name = ""
    public var url = ""
    public var destination = "Use account default"
    public init() {}
}
