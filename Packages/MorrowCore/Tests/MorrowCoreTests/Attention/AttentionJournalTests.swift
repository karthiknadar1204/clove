import Foundation
import Testing
@testable import MorrowCore

@Suite("Attention planning and durable claims")
struct AttentionJournalTests {
    private let now = Date(timeIntervalSince1970: 1_795_000_000)

    private func event(id: String = "current", aliases: Set<String> = ["stable-base"],
                       start: Date? = nil, fresh: Bool = true, linked: Bool = true) throws -> AttentionEvent {
        let start = start ?? now.addingTimeInterval(600)
        return AttentionEvent(id: id, aliases: aliases, calendarKeys: ["owned"], title: "Private meeting title",
                              calendarLabel: "Private calendar", start: start, end: start.addingTimeInterval(1800),
                              meetURL: linked ? try MeetingURL("https://meet.google.com/abc-defg-hij") : nil, fresh: fresh)
    }

    private func preferences() -> AttentionPreferences {
        var value = AttentionPreferences()
        value.systemEnabled = true
        value.autoOpenCalendars = ["owned"]
        return value
    }

    private func plan(_ journal: inout AttentionJournal, _ events: [AttentionEvent], at time: Date? = nil,
                      preferences: AttentionPreferences? = nil, licensed: Bool = true,
                      notificationsAllowed: Bool = true) throws -> AttentionPlan {
        try journal.reconcile(events: events, preferences: preferences ?? self.preferences(), now: time ?? now,
                              licensed: licensed, notificationsAllowed: notificationsAllowed)
    }

    private func restarted(_ journal: AttentionJournal) throws -> AttentionJournal {
        try JSONDecoder().decode(AttentionJournal.self, from: JSONEncoder().encode(journal))
    }

    @Test func defaultsRequireExplicitOptIn() throws {
        var journal = AttentionJournal()
        let result = try plan(&journal, [event()], preferences: AttentionPreferences())
        #expect(result.notifications.isEmpty)
        #expect(result.fullScreen.isEmpty)
        #expect(result.autoOpen.isEmpty)
        #expect(AttentionPreferences().leadMinutes == 5)
        #expect(AttentionPreferences().snoozeMinutes == 2)
        #expect(AttentionPreferences().cancelCountdown)
    }

    @Test func settingsAndUntrustedEventsAreValidated() throws {
        var prefs = preferences()
        prefs.leadMinutes = 3
        #expect(throws: AttentionError.invalidPreferences) { try prefs.validated() }
        prefs = preferences(); prefs.snoozeMinutes = 30
        #expect(throws: AttentionError.invalidPreferences) { try prefs.validated() }
        var value = try event()
        value.end = value.start
        #expect(throws: AttentionError.invalidEvent) { try value.validated() }
        value = try event(); value.aliases = []
        #expect(throws: AttentionError.invalidEvent) { try value.validated() }
    }

    @Test func futureEnqueuedNoticeKeepsIdentifierAcrossRestartAndSourceMerge() throws {
        var journal = AttentionJournal()
        let value = try event(aliases: ["google", "base"])
        let original = try #require(plan(&journal, [value]).notifications.first)
        #expect(original.fireDate == value.start.addingTimeInterval(-300))
        #expect(journal.claim(original, now: now) == true)
        journal = try restarted(journal)
        var merged = value
        merged.id = "earlier-canonical-id"; merged.aliases = ["google", "eventkit", "base"]
        let result = try plan(&journal, [merged])
        #expect(result.notifications.map(\.id) == [original.id])
        #expect(result.notifications.first?.eventID == "earlier-canonical-id")
        #expect(journal.records.count == 1)
        #expect(journal.records.first?.aliases == ["google", "eventkit", "base"])
    }

    @Test func enqueuedPastFireNoticeIsRetainedWithoutBeingReposted() throws {
        var journal = AttentionJournal()
        let value = try event()
        let action = try #require(plan(&journal, [value]).notifications.first)
        #expect(journal.markNotificationEnqueued(token: action.id, now: now) == true)
        journal = try restarted(journal)
        let afterWake = try plan(&journal, [value], at: action.fireDate.addingTimeInterval(20))
        #expect(afterWake.notifications.isEmpty)
        #expect(afterWake.retainedNotificationIDs == [action.id])
        #expect(journal.markNotificationEnqueued(token: action.id, now: action.fireDate.addingTimeInterval(20)) == false)
        let tooLate = try plan(&journal, [value], at: action.fireDate.addingTimeInterval(61))
        #expect(tooLate.notifications.isEmpty)
        #expect(tooLate.retainedNotificationIDs.isEmpty)
        #expect(tooLate.cancelledNotificationIDs.contains(action.id))
    }

    @Test func freshNoticeCatchupHasStrictSixtySecondWindow() throws {
        let value = try event()
        let fire = value.start.addingTimeInterval(-300)
        var onTime = AttentionJournal()
        let result = try plan(&onTime, [value], at: fire.addingTimeInterval(60))
        let item = try #require(result.notifications.first)
        #expect(onTime.claim(item, now: fire.addingTimeInterval(60)) == true)
        var late = AttentionJournal()
        #expect(try plan(&late, [value], at: fire.addingTimeInterval(60.01)).notifications.isEmpty)
    }

    @Test func deliveredNoticesAreNeverRepostedEvenWhenSystemDeliveryIsCleared() throws {
        var journal = AttentionJournal()
        let value = try event()
        let item = try #require(plan(&journal, [value]).notifications.first)
        #expect(journal.markNotificationEnqueued(token: item.id, now: now) == true)
        #expect(journal.markNotificationDelivered(token: item.id, now: item.fireDate) == true)
        journal = try restarted(journal)
        #expect(try plan(&journal, [value], at: item.fireDate.addingTimeInterval(2)).notifications.isEmpty)
    }

    @Test func fullscreenAndSystemClaimsAreIndependent() throws {
        var prefs = preferences(); prefs.fullScreen = true
        let value = try event()
        let fire = value.start.addingTimeInterval(-300)
        var journal = AttentionJournal()
        let result = try plan(&journal, [value], at: fire, preferences: prefs)
        let notification = try #require(result.notifications.first)
        let fullScreen = try #require(result.fullScreen.first)
        #expect(notification.id != fullScreen.id)
        #expect(journal.claim(notification, now: fire) == true)
        #expect(journal.claim(fullScreen, now: fire) == true)
        #expect(journal.claim(fullScreen, now: fire) == false)
        var denied = AttentionJournal()
        let deniedResult = try plan(&denied, [value], at: fire, preferences: prefs, notificationsAllowed: false)
        #expect(deniedResult.notifications.isEmpty)
        #expect(deniedResult.fullScreen.count == 1)
    }

    @Test func staleUnlicensedAndMissingEventsCannotExecuteOldActions() throws {
        let value = try event()
        var journal = AttentionJournal()
        let item = try #require(plan(&journal, [value]).notifications.first)
        var stale = value; stale.fresh = false
        let staleResult = try plan(&journal, [stale])
        #expect(staleResult.notifications.isEmpty && staleResult.autoOpen.isEmpty)
        #expect(staleResult.cancelledNotificationIDs.contains(item.id))
        #expect(journal.claim(item, now: now) == false)
        #expect(try plan(&journal, [value], licensed: false).autoOpen.isEmpty)
        _ = try plan(&journal, [value])
        let removed = try plan(&journal, [])
        #expect(removed.notifications.isEmpty && removed.autoOpen.isEmpty)
        #expect(journal.claim(item, now: now) == false)
    }

    @Test func ordinaryEventsMayRemindButNeverAutoOpen() throws {
        var journal = AttentionJournal()
        let result = try plan(&journal, [event(linked: false)])
        #expect(result.notifications.count == 1)
        #expect(result.autoOpen.isEmpty)
        var prefs = preferences(); prefs.autoOpenCalendars = ["different-calendar"]
        #expect(try plan(&journal, [event()], preferences: prefs).autoOpen.isEmpty)
    }

    @Test func countdownDoesNotClaimOpeningAndCanBeDisabled() throws {
        var journal = AttentionJournal()
        let value = try event()
        let item = try #require(plan(&journal, [value]).autoOpen.first)
        #expect(item.countdownDate == value.start.addingTimeInterval(-10))
        #expect(journal.claim(item, now: value.start.addingTimeInterval(-1)) == false)
        var prefs = preferences(); prefs.cancelCountdown = false
        #expect(try plan(&journal, [value], preferences: prefs).autoOpen.first?.countdownDate == nil)
        #expect(journal.claim(item, now: value.start) == true)
        #expect(journal.claim(item, now: value.start) == false)
    }

    @Test func autoOpenClaimSurvivesCrashFailureSourceMergeAndTimeEdit() throws {
        var journal = AttentionJournal()
        let value = try event()
        let item = try #require(plan(&journal, [value], at: value.start).autoOpen.first)
        #expect(journal.claim(item, now: value.start) == true)
        journal = try restarted(journal)
        var edited = value
        edited.start = value.start.addingTimeInterval(600); edited.end = value.end.addingTimeInterval(600)
        edited.id = "merged-canonical"; edited.aliases.insert("new-source")
        #expect(try plan(&journal, [edited], at: value.start).autoOpen.isEmpty)
        #expect(journal.markAutoOpenResult(token: item.id, opened: false) == true)
        #expect(try plan(&journal, [edited], at: edited.start).autoOpen.isEmpty)
    }

    @Test func autoOpenSleepCatchupNeverOpensOldMeetings() throws {
        let value = try event()
        var journal = AttentionJournal()
        let item = try #require(plan(&journal, [value], at: value.start.addingTimeInterval(60)).autoOpen.first)
        #expect(journal.claim(item, now: value.start.addingTimeInterval(60)) == true)
        var late = AttentionJournal()
        #expect(try plan(&late, [value], at: value.start.addingTimeInterval(60.01)).autoOpen.isEmpty)
    }

    @Test func cancellingCountdownIsDurableWithoutSuppressingReminder() throws {
        var journal = AttentionJournal()
        let value = try event()
        let item = try #require(plan(&journal, [value]).autoOpen.first)
        #expect(journal.cancelAutoOpen(recordID: item.recordID, now: now) == true)
        journal = try restarted(journal)
        let result = try plan(&journal, [value])
        #expect(result.autoOpen.isEmpty)
        #expect(result.notifications.count == 1)
        #expect(journal.claim(item, now: value.start) == false)
    }

    @Test func manualAcceptedJoinSuppressesLaterAutoEvenBeforeDiscovery() throws {
        var journal = AttentionJournal()
        #expect(journal.recordManualOpen(aliases: ["stable-base"], now: now) == true)
        journal = try restarted(journal)
        #expect(try plan(&journal, [event()]).autoOpen.isEmpty)
        #expect(journal.recordManualOpen(aliases: ["stable-base", "google"], now: now) == false)
    }

    @Test func manualClaimLearnsMergedAliasesBeforeRestartAndSourceRemoval() throws {
        var journal = AttentionJournal()
        #expect(journal.recordManualOpen(aliases: ["source-a"], now: now) == true)
        #expect(journal.recordManualOpen(aliases: ["source-a", "source-b"], now: now) == false)
        journal = try restarted(journal)
        let remaining = try event(aliases: ["source-b"])
        #expect(try plan(&journal, [remaining]).autoOpen.isEmpty)
        #expect(journal.manualOpenClaims.count == 1)
    }

    @Test func trustedDetachedOccurrenceBridgePreservesEveryClaimChannel() throws {
        var journal = AttentionJournal()
        var prefs = preferences(); prefs.fullScreen = true
        let original = try event(aliases: ["logical-series/original-start"])
        let fire = original.start.addingTimeInterval(-300)
        let alerts = try plan(&journal, [original], at: fire, preferences: prefs)
        let notice = try #require(alerts.notifications.first)
        let fullScreen = try #require(alerts.fullScreen.first)
        #expect(journal.claim(notice, now: fire) == true)
        #expect(journal.claim(fullScreen, now: fire) == true)
        let auto = try #require(plan(&journal, [original], at: original.start, preferences: prefs).autoOpen.first)
        #expect(journal.claim(auto, now: original.start) == true)
        #expect(journal.mergeAliases(["logical-series/original-start", "physical-detached/original-start"], now: original.start) == true)
        journal = try restarted(journal)
        let detached = try event(id: "detached", aliases: ["physical-detached/original-start"], start: original.start)
        let result = try plan(&journal, [detached], at: original.start, preferences: prefs)
        #expect(result.notifications.isEmpty && result.fullScreen.isEmpty && result.autoOpen.isEmpty)
        #expect(journal.records.count == 1)
        #expect(journal.records.first?.id == notice.recordID)
    }

    @Test func trustedAliasBridgePreservesManualOnlyHistoryWithoutInventingAnEvent() throws {
        var journal = AttentionJournal()
        #expect(journal.recordManualOpen(aliases: ["logical"], now: now) == true)
        #expect(journal.mergeAliases(["logical", "physical"], now: now) == true)
        #expect(journal.records.isEmpty)
        journal = try restarted(journal)
        #expect(try plan(&journal, [event(aliases: ["physical"])]).autoOpen.isEmpty)
        #expect(journal.mergeAliases(["unseen"], now: now) == false)
    }

    @Test func rescheduledEventCancelsOldNoticeAndPlansNewGeneration() throws {
        var journal = AttentionJournal()
        var value = try event()
        let item = try #require(plan(&journal, [value]).notifications.first)
        #expect(journal.claim(item, now: now) == true)
        value.start = value.start.addingTimeInterval(600); value.end = value.end.addingTimeInterval(600)
        let result = try plan(&journal, [value])
        #expect(result.notifications.count == 1)
        #expect(result.notifications.first?.id != item.id)
        #expect(result.cancelledNotificationIDs.contains(item.id))
        #expect(result.notifications.first?.recordID == item.recordID)
        #expect(journal.claim(item, now: now) == false)
    }

    @Test func leadTimeEditReplacesGenerationWithoutOpeningTwice() throws {
        var journal = AttentionJournal()
        let value = try event()
        let before = try plan(&journal, [value])
        let item = try #require(before.notifications.first)
        let auto = try #require(before.autoOpen.first)
        var prefs = preferences(); prefs.leadMinutes = 2
        let after = try plan(&journal, [value], preferences: prefs)
        #expect(after.notifications.first?.id != item.id)
        #expect(after.cancelledNotificationIDs.contains(item.id))
        #expect(after.autoOpen.first?.id == auto.id)
    }

    @Test func explicitLeadOverridesDefaultUntilClearedAndCancelsSupersededClaims() throws {
        var journal = AttentionJournal()
        var prefs = preferences()
        prefs.fullScreen = true
        var value = try event(start: now.addingTimeInterval(7200))
        let original = try #require(plan(&journal, [value], preferences: prefs).notifications.first)
        #expect(original.fireDate == value.start.addingTimeInterval(-300))
        #expect(journal.claim(original, now: now) == true)
        value.reminder = .minutesBefore(15)
        let custom = try plan(&journal, [value], preferences: prefs)
        let changed = try #require(custom.notifications.first)
        #expect(changed.fireDate == value.start.addingTimeInterval(-900))
        #expect(custom.fullScreen.map(\.fireDate) == [changed.fireDate])
        #expect(custom.cancelledNotificationIDs.contains(original.id))
        #expect(journal.claim(original, now: now) == false)
        #expect(journal.claim(changed, now: now) == true)
        journal = try restarted(journal)
        prefs.leadMinutes = 10
        let restored = try plan(&journal, [value], preferences: prefs)
        #expect(restored.notifications.map(\.id) == [changed.id])
        #expect(journal.snooze(recordID: changed.recordID, minutes: 2, now: now) == true)
        value.reminder = .off
        let silent = try plan(&journal, [value], preferences: prefs)
        #expect(silent.notifications.isEmpty)
        #expect(silent.fullScreen.isEmpty)
        #expect(silent.cancelledNotificationIDs.contains(changed.id))
        #expect(silent.autoOpen.map(\.fireDate) == [value.start])
        value.reminder = nil
        let standard = try plan(&journal, [value], preferences: prefs)
        #expect(standard.notifications.map(\.fireDate) == [value.start.addingTimeInterval(-600)])
    }

    @Test func allDayNeedsExplicitReminderUsesCalendarTimeAndNeverOpensMeet() throws {
        var journal = AttentionJournal()
        var prefs = preferences()
        prefs.fullScreen = true
        let zone = try #require(TimeZone(identifier: "America/New_York"))
        let day = try LocalDay(year: 2027, month: 3, day: 14)
        let first = try #require(day.date(in: zone))
        var value = try event(start: first)
        value.end = try #require(day.adding(days: 3)?.date(in: zone))
        value.allDayTimeZone = zone
        let before = first.addingTimeInterval(-3600)
        let implicit = try plan(&journal, [value], at: before, preferences: prefs)
        #expect(implicit.notifications.isEmpty && implicit.fullScreen.isEmpty && implicit.autoOpen.isEmpty)
        value.reminder = .day(daysBefore: 0, hour: 9, minute: 15)
        let explicitlyScheduled = try plan(&journal, [value], at: before, preferences: prefs)
        let item = try #require(explicitlyScheduled.notifications.first)
        #expect(item.fireDate == first.addingTimeInterval(8 * 3600 + 15 * 60))
        #expect(explicitlyScheduled.fullScreen.map(\.fireDate) == [item.fireDate])
        #expect(explicitlyScheduled.autoOpen.isEmpty)
        #expect(journal.claim(item, now: before) == true)
        journal = try restarted(journal)
        let during = try plan(&journal, [value], at: first, preferences: prefs)
        #expect(during.notifications.map(\.id) == [item.id])
        #expect(during.autoOpen.isEmpty)
        value.reminder = .day(daysBefore: 0, hour: 11, minute: 0)
        let changed = try plan(&journal, [value], at: first, preferences: prefs)
        #expect(changed.notifications.map(\.fireDate) == [first.addingTimeInterval(10 * 3600)])
        #expect(changed.cancelledNotificationIDs.contains(item.id))
        #expect(try plan(&journal, [value], at: first, preferences: prefs, licensed: false).notifications.isEmpty)
        #expect(try plan(&journal, [value], at: first, preferences: prefs, notificationsAllowed: false).notifications.isEmpty)
        prefs.paused = true
        #expect(try plan(&journal, [value], at: first, preferences: prefs).fullScreen.isEmpty)
        prefs.paused = false
        value.reminder = .off
        let disabled = try plan(&journal, [value], at: first, preferences: prefs)
        #expect(disabled.notifications.isEmpty && disabled.fullScreen.isEmpty && disabled.autoOpen.isEmpty)
    }

    @Test func recurringAllDayAlertsFollowLocalDatesAcrossDSTAndSkipNonexistentTimes() throws {
        var journal = AttentionJournal()
        let zone = try #require(TimeZone(identifier: "America/New_York"))
        let firstDay = try LocalDay(year: 2027, month: 3, day: 14)
        let start = try #require(firstDay.date(in: zone))
        var first = try event(id: "first", aliases: ["series/first"], start: start)
        first.end = try #require(firstDay.adding(days: 1)?.date(in: zone))
        first.allDayTimeZone = zone
        first.reminder = .day(daysBefore: 1, hour: 9, minute: 0)
        var second = try event(id: "second", aliases: ["series/second"], start: first.end)
        second.end = try #require(firstDay.adding(days: 2)?.date(in: zone))
        second.allDayTimeZone = zone
        second.reminder = first.reminder
        let before = start.addingTimeInterval(-86400)
        let result = try plan(&journal, [first, second], at: before)
        #expect(result.notifications.map(\.fireDate) == [start.addingTimeInterval(-15 * 3600), start.addingTimeInterval(8 * 3600)])
        second.reminder = .day(daysBefore: 1, hour: 2, minute: 30)
        let edited = try plan(&journal, [first, second], at: before)
        #expect(edited.notifications.map(\.eventID) == ["first"])
        first.fresh = false
        #expect(try plan(&journal, [first, second], at: before).notifications.isEmpty)
    }

    @Test func snoozeDismissAndMuteArePerOccurrence() throws {
        var journal = AttentionJournal()
        let value = try event()
        let item = try #require(plan(&journal, [value]).notifications.first)
        #expect(journal.snooze(recordID: item.recordID, minutes: 2, now: now) == true)
        let snoozed = try plan(&journal, [value])
        #expect(snoozed.notifications.first?.fireDate == now.addingTimeInterval(120))
        #expect(snoozed.notifications.first?.id != item.id)
        #expect(journal.dismiss(recordID: item.recordID, now: now) == true)
        #expect(try plan(&journal, [value]).notifications.isEmpty)
        #expect(journal.mute(recordID: item.recordID, now: now) == true)
        #expect(journal.snooze(recordID: item.recordID, minutes: 2, now: now) == false)
        let tomorrow = try event(id: "next-occurrence", aliases: ["same-series-next-day"], start: value.start.addingTimeInterval(86400))
        #expect(try plan(&journal, [value, tomorrow]).notifications.count == 1)
    }

    @Test func timeEditResetsDismissalButRetainsExplicitMute() throws {
        var journal = AttentionJournal()
        var value = try event()
        let item = try #require(plan(&journal, [value]).notifications.first)
        #expect(journal.dismiss(recordID: item.recordID, now: now) == true)
        value.start = value.start.addingTimeInterval(600); value.end = value.end.addingTimeInterval(600)
        #expect(try plan(&journal, [value]).notifications.count == 1)
        #expect(journal.mute(recordID: item.recordID, now: now) == true)
        value.start = value.start.addingTimeInterval(600); value.end = value.end.addingTimeInterval(600)
        #expect(try plan(&journal, [value]).notifications.isEmpty)
    }

    @Test func aliasUnionMergesPreviousIndependentHistoriesWithoutReopening() throws {
        var journal = AttentionJournal()
        let a = try event(id: "a", aliases: ["source-a"])
        let b = try event(id: "b", aliases: ["source-b"])
        _ = try plan(&journal, [a])
        let second = try #require(plan(&journal, [b], at: b.start).autoOpen.first)
        #expect(journal.claim(second, now: b.start) == true)
        var merged = a; merged.aliases = ["source-a", "source-b"]
        let result = try plan(&journal, [merged], at: a.start)
        #expect(journal.records.count == 1)
        #expect(result.autoOpen.isEmpty)
        #expect(journal.autoOpenClaims.allSatisfy { $0.recordID == journal.records.first?.id })
    }

    @Test func overlappingInputAliasesProduceOneActionPerLogicalOccurrence() throws {
        var journal = AttentionJournal()
        let a = try event(id: "a", aliases: ["source-a"])
        var b = try event(id: "b", aliases: ["source-b"])
        b.calendarKeys = ["second-calendar"]
        let bridge = try event(id: "bridge", aliases: ["source-a", "source-b"])
        let result = try plan(&journal, [a, b, bridge])
        #expect(result.notifications.count == 1)
        #expect(result.autoOpen.count == 1)
        #expect(journal.records.count == 1)
    }

    @Test func aStaleAliasCannotReplaceFreshTimingOrLink() throws {
        var journal = AttentionJournal()
        let fresh = try event(id: "a-fresh", aliases: ["shared", "fresh"])
        let stale = try event(id: "z-stale", aliases: ["shared", "stale"],
                              start: fresh.start.addingTimeInterval(600), fresh: false, linked: false)
        let result = try plan(&journal, [fresh, stale])
        #expect(result.notifications.count == 1)
        #expect(result.autoOpen.first?.start == fresh.start)
        #expect(result.autoOpen.first?.eventID == fresh.id)
        #expect(journal.records.first?.start == fresh.start)
        let action = try #require(result.autoOpen.first)
        #expect(journal.claim(action, now: fresh.start) == true)
    }

    @Test func journalRetainsNoTitlesCalendarsOrMeetingURLs() throws {
        var journal = AttentionJournal()
        _ = try plan(&journal, [event()])
        let encoded = String(decoding: try JSONEncoder().encode(journal), as: UTF8.self)
        #expect(!encoded.contains("Private meeting title"))
        #expect(!encoded.contains("Private calendar"))
        #expect(!encoded.contains("meet.google.com"))
        #expect(!encoded.contains("allowedActionIDs"))
    }

    @Test func oldHistoryIsPrunedAfterThirtyDays() throws {
        var journal = AttentionJournal()
        let value = try event()
        let item = try #require(plan(&journal, [value], at: value.start).autoOpen.first)
        #expect(journal.claim(item, now: value.start) == true)
        #expect(journal.recordManualOpen(aliases: value.aliases, now: value.start) == true)
        _ = try plan(&journal, [], at: value.end.addingTimeInterval(30 * 86400 + 1))
        #expect(journal.records.isEmpty)
        #expect(journal.notificationClaims.isEmpty)
        #expect(journal.autoOpenClaims.isEmpty)
        #expect(journal.manualOpenClaims.isEmpty)
    }
}
