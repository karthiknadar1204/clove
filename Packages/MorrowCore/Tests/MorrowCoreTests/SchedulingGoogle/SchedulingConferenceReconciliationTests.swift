import Foundation
import Testing
@testable import MorrowCore

struct SchedulingConferenceReconciliationTests {
    @Test func lostMeetAdditionWithoutAnAppliedPatchRemainsUnknown() async throws {
        let fixture = try await SchedulingGoogleFixture.make(); defer { fixture.local.cleanup() }
        var target = try schedulingRecord()
        target.hangoutLink = nil
        target.location = "Design room"; target.description = "Review the draft"
        await fixture.client.put(target)
        await fixture.client.failPatch(.offline)
        let pending = try await fixture.service.saveScheduledEvent(draft: schedulingDraft(connectionID: fixture.connection.id, conference: .googleMeet), target: target)
        #expect(pending.state == .unknown)
        await #expect(throws: ProviderError.unknownOutcome) { try await fixture.service.reconcile(operationID: pending.id) }
        #expect(try await fixture.store.googleOperations().first?.state == .unknown)
        #expect(await fixture.client.patches.count == 1)
        #expect(await fixture.client.inserts.isEmpty)
    }

    @Test func lostMeetAdditionWithAnAppliedPendingRequestReconcilesTheSameEvent() async throws {
        let fixture = try await SchedulingGoogleFixture.make(); defer { fixture.local.cleanup() }
        var target = try schedulingRecord()
        target.hangoutLink = nil
        target.location = "Design room"; target.description = "Review the draft"
        await fixture.client.put(target)
        var applied = target
        applied.conferenceData = .init(entryPoints: nil, createRequest: .init(status: .init(statusCode: "pending")))
        await fixture.client.failPatch(.offline, applying: applied)
        let pending = try await fixture.service.saveScheduledEvent(draft: schedulingDraft(connectionID: fixture.connection.id, conference: .googleMeet), target: target)
        #expect(pending.state == .unknown)
        let reconciled = try await fixture.service.reconcile(operationID: pending.id)
        #expect(reconciled.state == .succeeded)
        #expect(reconciled.eventID == target.id)
        #expect(reconciled.event?.conferenceState == "pending")
        #expect(reconciled.meetLink == nil)
        #expect(await fixture.client.patches.count == 1)
        #expect(await fixture.client.inserts.isEmpty)
    }

    @Test(arguments: [false, true])
    func lostMeetRemovalRequiresConferenceAbsence(applied: Bool) async throws {
        let fixture = try await SchedulingGoogleFixture.make(); defer { fixture.local.cleanup() }
        var target = try schedulingRecord()
        target.location = "Design room"; target.description = "Review the draft"
        await fixture.client.put(target)
        var removed = target; removed.hangoutLink = nil; removed.conferenceData = nil
        await fixture.client.failPatch(.offline, applying: applied ? removed : nil)
        let pending = try await fixture.service.saveScheduledEvent(draft: schedulingDraft(connectionID: fixture.connection.id), target: target)
        #expect(pending.state == .unknown)
        if applied {
            let reconciled = try await fixture.service.reconcile(operationID: pending.id)
            #expect(reconciled.state == .succeeded)
            #expect(reconciled.eventID == target.id)
            #expect(reconciled.meetLink == nil)
        } else {
            await #expect(throws: ProviderError.unknownOutcome) { try await fixture.service.reconcile(operationID: pending.id) }
            #expect(try await fixture.store.googleOperations().first?.state == .unknown)
        }
        #expect(await fixture.client.patches.count == 1)
        #expect(await fixture.client.inserts.isEmpty)
    }
}
