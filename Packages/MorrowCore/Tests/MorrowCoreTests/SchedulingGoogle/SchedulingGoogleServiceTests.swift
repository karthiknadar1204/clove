import Foundation
import Testing
@testable import MorrowCore

struct SchedulingGoogleServiceTests {
    @Test func reconciledAbsenceOffersExplicitSameIdentityRetry() async throws {
        let fixture = try await SchedulingGoogleFixture.make(); defer { fixture.local.cleanup() }
        await fixture.client.failInsert(.offline)
        let pending = try await fixture.service.saveScheduledEvent(draft: schedulingDraft(connectionID: fixture.connection.id))
        #expect(pending.state == .unknown)
        let absent = try await fixture.service.reconcile(operationID: pending.id)
        #expect(absent.state == .failed && absent.failure == ProviderError.notFound.rawValue)
        #expect(try await fixture.store.googleOperations().first?.state == .failed)
        await fixture.client.failInsert(nil)
        let retried = try await fixture.service.retryEvent(operationID: pending.id)
        #expect(retried.state == .succeeded && retried.eventID == pending.eventID)
        #expect(await fixture.client.inserts.map(\.eventID) == [pending.eventID, pending.eventID])
    }
    @Test func conferenceRepairRefusesAnAlreadyReadyFreshProviderRecord() async throws {
        let fixture = try await SchedulingGoogleFixture.make(); defer { fixture.local.cleanup() }
        var old = try schedulingRecord(); old.hangoutLink = nil
        old.conferenceData = .init(entryPoints: nil, createRequest: .init(status: .init(statusCode: "failure")))
        var ready = old; ready.hangoutLink = "https://meet.google.com/abc-defg-hij"
        await fixture.client.put(ready)
        await #expect(throws: ProviderError.unsupported) { try await fixture.service.repairConference(draft: schedulingDraft(connectionID: fixture.connection.id, conference: .googleMeet), target: old) }
        #expect(await fixture.client.patches.isEmpty)
    }
    @Test func ownerCanCreateWithoutMeetCapability() async throws {
        let fixture = try await SchedulingGoogleFixture.make(supportsMeet: false)
        defer { fixture.local.cleanup() }
        let plain = schedulingDraft(connectionID: fixture.connection.id)
        let saved = try await fixture.service.saveScheduledEvent(draft: plain)
        #expect(saved.state == .succeeded)
        #expect(await fixture.client.inserts.count == 1)
        var unsupported = plain; unsupported.scheduling?.conference = .googleMeet
        await #expect(throws: ProviderError.unsupported) { try await fixture.service.saveScheduledEvent(draft: unsupported) }
        #expect(await fixture.client.inserts.count == 1)
        #expect(try await fixture.store.googleOperations().count == 1)
    }

    @Test func noConferenceRetryReusesIdentityWithoutRequiringMeetCapability() async throws {
        let fixture = try await SchedulingGoogleFixture.make(supportsMeet: false)
        defer { fixture.local.cleanup() }
        await fixture.client.failInsert(.offline)
        let pending = try await fixture.service.saveScheduledEvent(draft: schedulingDraft(connectionID: fixture.connection.id))
        #expect(pending.state == .unknown)
        await fixture.client.failInsert(nil)
        let recovered = try await fixture.service.retryEvent(operationID: pending.id)
        #expect(recovered.state == .succeeded)
        #expect(recovered.id == pending.id)
        #expect(recovered.eventID == pending.eventID)
        #expect(await fixture.client.inserts.map(\.eventID) == [pending.eventID, pending.eventID])
        #expect(await fixture.client.spaces == 0)
    }

    @Test(arguments: ["targetOrganizer", "currentOrganizer", "owner", "missingEtag", "changedEtag"])
    func editsRequireOrganizerOwnerAndUnchangedETag(_ gate: String) async throws {
        let fixture = try await SchedulingGoogleFixture.make(role: gate == "owner" ? "writer" : "owner")
        defer { fixture.local.cleanup() }
        var target = try schedulingRecord()
        var current = target
        if gate == "targetOrganizer" { target.organizer?.isSelf = false }
        if gate == "currentOrganizer" { current.organizer?.isSelf = false }
        if gate == "missingEtag" { target.etag = nil }
        if gate == "changedEtag" { current.etag = "new-etag" }
        await fixture.client.put(current)
        let draft = schedulingDraft(connectionID: fixture.connection.id)
        let expected: ProviderError = ["missingEtag", "changedEtag"].contains(gate) ? .changedEvent : .unsupported
        await #expect(throws: expected) { try await fixture.service.saveScheduledEvent(draft: draft, target: target) }
        #expect(await fixture.client.patches.isEmpty)
        #expect(await fixture.client.inserts.isEmpty)
        #expect(try await fixture.store.googleOperations().isEmpty)
    }

    @Test func recurrenceInstanceEditPreservesIdentityAndRejectsSeriesScope() async throws {
        let fixture = try await SchedulingGoogleFixture.make()
        defer { fixture.local.cleanup() }
        var target = try schedulingRecord(id: "series-instance")
        target.recurringEventId = "series-master"; target.originalStartTime = target.start
        await fixture.client.put(target)
        var draft = schedulingDraft(connectionID: fixture.connection.id, scope: .series)
        await #expect(throws: ProviderError.unsupported) { try await fixture.service.saveScheduledEvent(draft: draft, target: target) }
        draft.scheduling?.scope = .occurrence
        let edited = try await fixture.service.saveScheduledEvent(draft: draft, target: target)
        #expect(edited.eventID == target.id)
        #expect(edited.event?.recurringEventId == "series-master")
        #expect(edited.event?.originalStartTime == target.originalStartTime)
        #expect(await fixture.client.inserts.isEmpty)
        #expect(await fixture.client.patches.count == 1)
    }

    @Test func seriesMasterRequiresExplicitSeriesScopeAndReviewedGuestReplacement() async throws {
        let fixture = try await SchedulingGoogleFixture.make()
        defer { fixture.local.cleanup() }
        var target = try schedulingRecord(id: "series-master")
        target.recurrence = ["RRULE:FREQ=DAILY;COUNT=3"]
        await fixture.client.put(target)
        var draft = schedulingDraft(connectionID: fixture.connection.id)
        await #expect(throws: ProviderError.unsupported) { try await fixture.service.saveScheduledEvent(draft: draft, target: target) }
        draft.scheduling?.scope = .series
        draft.scheduling?.replaceGuests = true
        await #expect(throws: ProviderError.invalidEvent) { try await fixture.service.saveScheduledEvent(draft: draft, target: target) }
        draft.invitationsConfirmed = true
        let changed = try await fixture.service.saveScheduledEvent(draft: draft, target: target)
        #expect(changed.eventID == target.id)
        #expect(changed.invitationRequestAccepted == true)
        #expect(await fixture.client.patches.count == 1)
    }

    @Test func unreviewedGuestsAndMissingWriteScopeNeverCreateOperations() async throws {
        let fixture = try await SchedulingGoogleFixture.make(scopes: GoogleScopes.required)
        defer { fixture.local.cleanup() }
        var draft = schedulingDraft(connectionID: fixture.connection.id, guests: ["guest@example.test"])
        await #expect(throws: ProviderError.invalidEvent) { try await fixture.service.saveScheduledEvent(draft: draft) }
        draft.invitationsConfirmed = true
        await #expect(throws: ProviderError.missingPermission) { try await fixture.service.saveScheduledEvent(draft: draft) }
        #expect(await fixture.client.inserts.isEmpty)
        #expect(try await fixture.store.googleOperations().isEmpty)
        #expect(try await fixture.store.providerConnections().first?.isActive == true)
    }

    @Test func successfulDeletionPersistsReceiptWithoutAnotherInsert() async throws {
        let fixture = try await SchedulingGoogleFixture.make()
        defer { fixture.local.cleanup() }
        let target = try schedulingRecord()
        await fixture.client.put(target)
        let operation = try await fixture.service.deleteScheduledEvent(draft: schedulingDraft(connectionID: fixture.connection.id), target: target)
        #expect(operation.kind == .delete)
        #expect(operation.state == .succeeded)
        #expect(operation.eventID == target.id)
        #expect(try await fixture.store.googleOperations().first == operation)
        #expect(await fixture.client.deletes.count == 1)
        #expect(await fixture.client.inserts.isEmpty)
    }

    @Test func lostDeleteResponseReconciles404AgainstTheSameIdentity() async throws {
        let fixture = try await SchedulingGoogleFixture.make()
        defer { fixture.local.cleanup() }
        let target = try schedulingRecord()
        await fixture.client.put(target)
        await fixture.client.failDelete(.offline, apply: true)
        let pending = try await fixture.service.deleteScheduledEvent(draft: schedulingDraft(connectionID: fixture.connection.id), target: target)
        #expect(pending.state == .unknown)
        let result = try await fixture.service.reconcile(operationID: pending.id)
        #expect(result.id == pending.id)
        #expect(result.eventID == target.id)
        #expect(result.state == .succeeded)
        #expect(result.failure == nil)
        #expect(await fixture.client.deletes.count == 1)
        #expect(await fixture.client.inserts.isEmpty)
    }

    @Test func pendingDeletionOfStillPresentEventRemainsUnknown() async throws {
        let fixture = try await SchedulingGoogleFixture.make()
        defer { fixture.local.cleanup() }
        let target = try schedulingRecord()
        await fixture.client.put(target)
        await fixture.client.failDelete(.offline)
        let pending = try await fixture.service.deleteScheduledEvent(draft: schedulingDraft(connectionID: fixture.connection.id), target: target)
        await #expect(throws: ProviderError.unknownOutcome) { try await fixture.service.reconcile(operationID: pending.id) }
        #expect(try await fixture.store.googleOperations().first?.state == .unknown)
        #expect(await fixture.client.deletes.count == 1)
    }

    @Test func pendingDeletionCanReconcileCancelledProviderRecord() async throws {
        let fixture = try await SchedulingGoogleFixture.make()
        defer { fixture.local.cleanup() }
        var target = try schedulingRecord()
        await fixture.client.put(target)
        await fixture.client.failDelete(.offline)
        let pending = try await fixture.service.deleteScheduledEvent(draft: schedulingDraft(connectionID: fixture.connection.id), target: target)
        target.status = "cancelled"; await fixture.client.put(target)
        #expect(try await fixture.service.reconcile(operationID: pending.id).state == .succeeded)
        #expect(await fixture.client.deletes.count == 1)
    }

    @Test func deletingRecurringEventRequiresTheSupportedScope() async throws {
        let fixture = try await SchedulingGoogleFixture.make()
        defer { fixture.local.cleanup() }
        var instance = try schedulingRecord(id: "series-instance")
        instance.recurringEventId = "series-master"; instance.originalStartTime = instance.start
        await fixture.client.put(instance)
        let draft = schedulingDraft(connectionID: fixture.connection.id, scope: .series)
        await #expect(throws: ProviderError.unsupported) { try await fixture.service.deleteScheduledEvent(draft: draft, target: instance) }
        #expect(await fixture.client.deletes.isEmpty)
        var series = try schedulingRecord(id: "series-master")
        series.recurrence = ["RRULE:FREQ=DAILY;COUNT=3"]
        await fixture.client.put(series)
        let occurrenceDraft = schedulingDraft(connectionID: fixture.connection.id, scope: .occurrence)
        await #expect(throws: ProviderError.unsupported) { try await fixture.service.deleteScheduledEvent(draft: occurrenceDraft, target: series) }
        #expect(await fixture.client.deletes.isEmpty)
    }

    @Test func failedConferenceRecoveryPatchesSavedEventAndNeverInserts() async throws {
        let fixture = try await SchedulingGoogleFixture.make()
        defer { fixture.local.cleanup() }
        var target = try schedulingRecord()
        target.hangoutLink = nil
        target.conferenceData = .init(entryPoints: nil, createRequest: .init(status: .init(statusCode: "failure")))
        await fixture.client.put(target)
        let repaired = try await fixture.service.repairConference(draft: schedulingDraft(connectionID: fixture.connection.id, conference: .googleMeet), target: target)
        #expect(repaired.kind == .conferenceRepair)
        #expect(repaired.eventID == target.id)
        #expect(repaired.state == .succeeded)
        #expect(repaired.meetLink?.isGoogleMeet == true)
        #expect(await fixture.client.patches.count == 1)
        #expect(await fixture.client.patches.first?.eventID == target.id)
        #expect(await fixture.client.inserts.isEmpty)
        #expect(await fixture.client.spaces == 0)
    }

    @Test func futureConflictReadDoesNotReplaceDefaultDisplayCache() async throws {
        let fixture = try await SchedulingGoogleFixture.make()
        defer { fixture.local.cleanup() }
        let original = try schedulingRecord(id: "display-event")
        await fixture.client.setRecords([original])
        let window = LoadedWindow(start: Date(timeIntervalSince1970: 1_795_478_400), end: Date(timeIntervalSince1970: 1_798_070_400))
        try await fixture.service.sync(connectionID: fixture.connection.id, windows: [window])
        let before = try #require(try await fixture.store.googleCache(connectionID: fixture.connection.id, calendarID: "primary"))
        var future = try schedulingRecord(id: "future-conflict")
        future.start = .init(dateTime: "2027-05-04T10:00:00Z", timeZone: "UTC")
        future.end = .init(dateTime: "2027-05-04T10:30:00Z", timeZone: "UTC")
        await fixture.client.setRecords([future])
        let requested = LoadedWindow(start: try #require(future.start?.instant()), end: try #require(future.end?.instant()))
        let coverage = try await fixture.service.conflictCoverage(connectionID: fixture.connection.id, window: requested)
        #expect(coverage.count == 1)
        #expect(coverage.first?.window == requested)
        #expect(coverage.first?.events.first?.identity.providerEventID == future.id)
        #expect(await fixture.client.reads.last?.windows == [requested])
        #expect(try await fixture.store.googleCache(connectionID: fixture.connection.id, calendarID: "primary") == before)
        #expect(try await fixture.store.state().snapshots.first?.events.first?.identity.providerEventID == original.id)
        let report = ConflictChecker.check(span: .timed(start: requested.start, end: requested.end, timeZoneID: "UTC"), expected: coverage.map(\.key), coverage: coverage, now: .now)
        #expect(report.isComplete)
        #expect(report.overlaps.first?.identity.providerEventID == future.id)
    }

    @Test func failedConflictReadIsExplicitlyIncompleteAndKeepsCachedEvents() async throws {
        let fixture = try await SchedulingGoogleFixture.make()
        defer { fixture.local.cleanup() }
        await fixture.client.setRecords([try schedulingRecord()])
        let window = LoadedWindow(start: Date(timeIntervalSince1970: 1_795_478_400), end: Date(timeIntervalSince1970: 1_798_070_400))
        try await fixture.service.sync(connectionID: fixture.connection.id, windows: [window])
        let before = try await fixture.store.googleCache(connectionID: fixture.connection.id, calendarID: "primary")
        await fixture.client.failReads(.offline)
        let coverage = try await fixture.service.conflictCoverage(connectionID: fixture.connection.id, window: window)
        #expect(coverage.first?.error == ProviderError.offline.rawValue)
        let report = ConflictChecker.check(span: .timed(start: window.start, end: window.end, timeZoneID: "UTC"), expected: coverage.map(\.key), coverage: coverage, now: .now)
        #expect(report.isComplete == false)
        #expect(report.alternatives.isEmpty)
        #expect(try await fixture.store.googleCache(connectionID: fixture.connection.id, calendarID: "primary") == before)
    }
}
