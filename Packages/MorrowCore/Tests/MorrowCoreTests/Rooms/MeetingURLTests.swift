import Testing
@testable import MorrowCore

struct MeetingURLTests {
    @Test(arguments: ["javascript:alert(1)", "file:///tmp/private", "https://user:password@meet.google.com/a", "https://", "no spaces please", ""])
    func rejectsUnsafeOrMalformedURLs(_ value: String) {
        #expect(throws: LocalDataError.invalidURL) { try MeetingURL(value) }
    }
    @Test func normalizesHostAndKeepsSignificantPathAndQuery() throws {
        let link = try MeetingURL(" HTTPS://MEET.GOOGLE.COM:443/Case?token=ExactValue ")
        #expect(link.value == "https://meet.google.com/Case?token=ExactValue")
        #expect(link.provider == nil, "A provider host alone is not a validated call path")
        #expect(try MeetingURL("https://meet.google.com/abc-defg-hij").provider == .google)
        #expect(try MeetingURL("https://meet.google.com.evil.example/room").provider == nil)
        #expect(try MeetingURL("https://example.com").provider == nil)
    }
    @Test func roomNameIsRequired() throws {
        let link = try MeetingURL("https://example.com/room")
        #expect(throws: LocalDataError.missingRoomName) { try SavedRoom(name: "  ", link: link) }
    }
}
