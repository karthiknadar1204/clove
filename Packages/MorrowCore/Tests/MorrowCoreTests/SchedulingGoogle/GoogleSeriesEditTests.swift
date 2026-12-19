import Testing
@testable import MorrowCore

struct GoogleSeriesEditTests {
    @Test(arguments: [
        ["RRULE:FREQ=WEEKLY"],
        ["RRULE:FREQ=WEEKLY;COUNT=4", "EXDATE:20270209T110000Z"],
        ["RRULE:FREQ=MONTHLY;COUNT=6;BYDAY=-1TH"]
    ])
    func rejectsLossySeriesChanges(rules: [String]) throws {
        var event = try schedulingRecord()
        event.recurrence = rules
        let fields = try #require(schedulingDraft(scope: .series).scheduling)
        #expect(throws: ProviderError.unsupported) {
            try event.validateSchedulingEdit(fields, calendarZone: "UTC")
        }
    }

    @Test func acceptsSupportedSeriesChangesOnlyOnTheMaster() throws {
        var event = try schedulingRecord()
        let rules = ["RRULE:FREQ=WEEKLY;COUNT=4"]
        event.recurrence = rules
        let series = try #require(schedulingDraft(scope: .series, recurrenceRules: rules).scheduling)
        let single = try #require(schedulingDraft().scheduling)
        try event.validateSchedulingEdit(series, calendarZone: "UTC")
        #expect(throws: ProviderError.unsupported) {
            try event.validateSchedulingEdit(single, calendarZone: "UTC")
        }
        event.recurrence = nil
        event.recurringEventId = "master"
        try event.validateSchedulingEdit(single, calendarZone: "UTC")
        #expect(throws: ProviderError.unsupported) {
            try event.validateSchedulingEdit(series, calendarZone: "UTC")
        }
    }
}
