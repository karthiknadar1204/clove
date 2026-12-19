import Testing
@testable import MorrowCore

struct ShellModelTests {
    @Test func statusReopenReturnsToAgendaWithoutLosingDrafts() {
        var model = ShellModel()
        model.meetingDraft.title = "Draft that must survive"
        model.roomDraft.name = "A room draft"
        model.select(.calendar)
        model.openAgenda()
        #expect(model.screen == .today)
        #expect(model.meetingDraft.title == "Draft that must survive")
        #expect(model.roomDraft.name == "A room draft")
    }

    @Test func sourceConnectionsAndLicensingHaveSeparatePreviewIdentities() {
        #expect(ScreenID.auth.ownerPhase == 3)
        #expect(ScreenID.licenseEntry.ownerPhase == 5)
        #expect(ScreenID.auth.isApproved)
        #expect(ScreenID.licenseEntry.isApproved == false)
    }

    @Test func completeApprovedAndProposedInventories() {
        #expect(ScreenID.approved.count == 64)
        #expect(ScreenID.proposed.count == 15)
        #expect(ScreenID.allCases.count == 79)
        #expect(Set(ScreenID.approved).isDisjoint(with: ScreenID.proposed))
    }
}
