import Testing
@testable import MorrowCore

struct CalendarMonthTests {
    @Test func approvedNovemberGridStartsOnSunday() {
        let cells = CalendarMonth(year: 2026, month: 11).cells
        #expect(cells.prefix(6).allSatisfy { $0 == nil })
        #expect(cells[6] == 1)
        #expect(cells.compactMap { $0 } == Array(1...30))
    }

    @Test func leapFebruaryIncludesLeapDay() {
        #expect(CalendarMonth(year: 2028, month: 2).cells.compactMap { $0 }.last == 29)
        #expect(CalendarMonth(year: 2027, month: 2).cells.compactMap { $0 }.last == 28)
    }

    @Test func monthNavigationCrossesYearInBothDirections() {
        #expect(CalendarMonth(year: 2026, month: 12).adding(months: 1) == CalendarMonth(year: 2027, month: 1))
        #expect(CalendarMonth(year: 2026, month: 1).adding(months: -1) == CalendarMonth(year: 2025, month: 12))
    }
}
