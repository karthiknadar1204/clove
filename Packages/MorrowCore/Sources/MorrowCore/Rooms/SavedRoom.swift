import Foundation

public struct SavedRoom: Codable, Identifiable, Equatable, Sendable {
    public let id: String
    public var name: String
    public var link: MeetingURL
    public var hostLabel: String
    public var destination: String
    public init(id: String = UUID().uuidString, name: String, link: MeetingURL, hostLabel: String = "", destination: String = "System default") throws {
        let title = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty, title.count <= 240 else { throw LocalDataError.missingRoomName }
        self.id = id; self.name = title; self.link = link; self.hostLabel = hostLabel; self.destination = destination
    }
}
