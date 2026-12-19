import SwiftUI
import MorrowCore

struct MorrowDayPicker: View {
    struct Selection {
        let identifier: String
        let title: String
        let day: LocalDay
        let today: LocalDay
        let choose: @MainActor (LocalDay) -> Void
    }

    let selection: Selection
    let dismiss: () -> Void
    @State private var cursor: LocalDay?
    @FocusState private var focused: Bool
    @Environment(\.colorScheme) private var scheme

    private var palette: Palette { Palette(scheme) }
    private var current: LocalDay { cursor ?? selection.day }
    private var month: CalendarMonth { CalendarMonth(year: current.year, month: current.month) }

    var body: some View {
        ViewThatFits(in: .vertical) {
            content.fixedSize(horizontal: false, vertical: true)
            ScrollView { content }
        }
        .padding(12)
        .foregroundStyle(palette.ink)
        .background {
            RoundedRectangle(cornerRadius: 13).fill(palette.elevated)
                .shadow(color: .black.opacity(palette.dark ? 0.4 : 0.15), radius: 12, y: 4)
        }
        .overlay(RoundedRectangle(cornerRadius: 13).strokeBorder(palette.fieldLine).allowsHitTesting(false))
        .focusable().focusEffectDisabled().focused($focused)
        .onAppear { focused = true }
        .onMoveCommand(perform: move)
        .onKeyPress(.return) { selection.choose(current); return .handled }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(selection.title)
        .accessibilityAction(.escape, dismiss)
    }

    private var content: some View {
        VStack(spacing: 6) {
            HStack(spacing: 4) {
                Text(monthTitle)
                    .morrowFont(15, weight: .semibold)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier(selection.identifier + ".month")
                Button("Today") { selection.choose(selection.today) }
                    .buttonStyle(.plain)
                    .morrowFont(12, weight: .medium)
                    .foregroundStyle(palette.accent)
                    .padding(.horizontal, 9).padding(.vertical, 5)
                    .background(palette.tint, in: .rect(cornerRadius: 7))
                    .accessibilityIdentifier(selection.identifier + ".today")
                IconButton(title: "Previous month", symbol: "chevron.left", identifier: selection.identifier + ".previous-month") {
                    moveMonth(-1)
                }
                IconButton(title: "Next month", symbol: "chevron.right", identifier: selection.identifier + ".next-month") {
                    moveMonth(1)
                }
            }
            LocalMonthGrid(month: month, selectedDay: selection.day, today: selection.today, cursor: cursor,
                           identifier: selection.identifier, hasEvents: { _ in false }, select: selection.choose)
        }
    }

    private var monthTitle: String {
        var style = Date.FormatStyle().month(.wide).year()
        style.timeZone = .gmt
        style.calendar = Calendar(identifier: .gregorian)
        return current.date(in: .gmt)?.formatted(style) ?? ""
    }

    private func moveMonth(_ offset: Int) {
        let target = month.adding(months: offset)
        guard let lastDay = target.cells.compactMap({ $0 }).last,
              let day = try? LocalDay(year: target.year, month: target.month, day: min(current.day, lastDay)) else { return }
        cursor = day
    }

    private func move(_ direction: MoveCommandDirection) {
        let offset: Int
        switch direction {
        case .up: offset = -7
        case .down: offset = 7
        case .left: offset = -1
        case .right: offset = 1
        @unknown default: return
        }
        if let day = current.adding(days: offset), (1...9999).contains(day.year) { cursor = day }
    }
}
