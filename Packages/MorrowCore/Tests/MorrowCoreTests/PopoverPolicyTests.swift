import Testing
@testable import MorrowCore

struct PopoverPolicyTests {
    @Test func unpinnedPopoverDismissesOutsideAndOnEscape() {
        let policy = PopoverPolicy()
        #expect(policy.shouldDismiss(for: .outsideClick))
        #expect(policy.shouldDismiss(for: .escape))
    }

    @Test func pinProtectsOnlyIncidentalDismissal() {
        let policy = PopoverPolicy(isPinned: true)
        #expect(policy.shouldDismiss(for: .outsideClick) == false)
        #expect(policy.shouldDismiss(for: .escape) == false)
        #expect(policy.shouldDismiss(for: .explicitClose))
        #expect(policy.shouldDismiss(for: .statusItemClick))
    }

    @Test func unpinRestoresDismissal() {
        var policy = PopoverPolicy(isPinned: true)
        policy.isPinned = false
        #expect(policy.shouldDismiss(for: .escape))
    }
}
