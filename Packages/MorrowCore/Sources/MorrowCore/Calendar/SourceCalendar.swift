import Foundation

public struct SourceCalendar: Codable, Identifiable, Equatable, Sendable {
    public let id: String
    public let sourceID: String
    public let accountID: String
    public var name: String
    public var sourceName: String
    public var colorHex: String
    public var timeZoneID: String
    public var allowsModifications: Bool
    public var isSelected: Bool
    public init(id: String, sourceID: String, accountID: String, name: String, sourceName: String, colorHex: String = "#6b57cf", timeZoneID: String = TimeZone.current.identifier, allowsModifications: Bool, isSelected: Bool = true) {
        self.id = id; self.sourceID = sourceID; self.accountID = accountID; self.name = name; self.sourceName = sourceName
        self.colorHex = colorHex; self.timeZoneID = timeZoneID; self.allowsModifications = allowsModifications; self.isSelected = isSelected
    }
    public var key: String { sourceID + ":" + id }
}
