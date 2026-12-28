import Testing
import MorrowCore

struct UpdateFeedTests {
    @Test(arguments: [nil, "", "http://127.0.0.1:53122/appcast.xml", "https://meetmorrow.space/updates/morrow/appcast.xml"])
    func acceptsOnlyConfiguredSources(_ value: String?) {
        let source = UpdateFeed(configuration: value)
        if value?.isEmpty != false {
            #expect(source == .paused)
            #expect(source.address == nil)
        } else {
            #expect(source.address == value)
        }
    }

    @Test(arguments: [
        "http://meetmorrow.space/updates/morrow/appcast.xml",
        "https://meetmorrow.space.example.org/updates/morrow/appcast.xml",
        "http://127.0.0.1:80/appcast.xml", "http://localhost:9000/appcast.xml",
        "http://127.0.0.1:65536/appcast.xml", "http://127.0.0.1:9000/appcast.xml?test=1",
        "http://127.0.0.1:9000@other.example/appcast.xml", "file:///tmp/appcast.xml",
        "$(MORROW_UPDATE_FEED_URL)"
    ])
    func unexpectedSourcesStayOffline(_ value: String) {
        let source = UpdateFeed(configuration: value)
        #expect(source == .invalid)
        #expect(source.address == nil)
    }
}
