/// A standalone Meet space. It is not a calendar event or invitation.
public struct GoogleMeetSpace: Sendable {
    public let name: String
    public let link: MeetingURL
    public init(name: String, link: MeetingURL) { self.name = name; self.link = link }
}
