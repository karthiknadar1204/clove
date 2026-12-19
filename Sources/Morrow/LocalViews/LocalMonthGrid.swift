import SwiftUI
import MorrowCore

struct LocalMonthGrid: View {
    let month: CalendarMonth
    let selectedDay: LocalDay
    let today: LocalDay
    let cursor: LocalDay?
    let identifier: String
    let hasEvents: (LocalDay) -> Bool
    let select: (LocalDay) -> Void
    @State private var hoveredDay: LocalDay?
    @Environment(\.colorScheme) private var scheme
    @Environment(\.morrowTextScale) private var scale
    @Environment(\.calendar) private var calendar

    private var palette: Palette { Palette(scheme) }
    private var daySize: CGFloat { max(30, 16 * scale + 10) }

    var body: some View {
        let weekdays = scale > 1.3 ? calendar.veryShortStandaloneWeekdaySymbols : calendar.shortStandaloneWeekdaySymbols
        let cells = month.cells
        Grid(horizontalSpacing: 0, verticalSpacing: 2) {
            GridRow {
                ForEach(0..<7, id: \.self) { column in
                    Text(weekdays[(column + 1) % 7])
                        .morrowFont(10.5, weight: .medium).foregroundStyle(palette.muted)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 4).accessibilityHidden(true)
                }
            }
            ForEach(0..<(cells.count / 7), id: \.self) { week in
                GridRow {
                    ForEach(0..<7, id: \.self) { column in
                        dayCell(cells[week * 7 + column])
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func dayCell(_ number: Int?) -> some View {
        if let number, let day = try? LocalDay(year: month.year, month: month.month, day: number) {
            dayButton(day, isToday: day == today)
        } else {
            Color.clear.frame(height: daySize).accessibilityHidden(true)
        }
    }

    private func dayButton(_ day: LocalDay, isToday: Bool) -> some View {
        let selected = day == selectedDay
        let marked = hasEvents(day)
        let label = day.date(in: .current)?.formatted(date: .complete, time: .omitted) ?? day.day.formatted()
        let value = [isToday ? "Today" : nil, marked ? "Has events" : nil].compactMap { $0 }.joined(separator: ", ")
        return Button { select(day) } label: {
            Text(day.day, format: .number).monospacedDigit()
                .morrowFont(12, weight: selected || isToday ? .semibold : .regular)
                .foregroundStyle(selected ? palette.onAccent : isToday ? palette.accent : palette.ink)
                .frame(width: daySize, height: daySize)
                .background(selected ? palette.accent : isToday || hoveredDay == day ? palette.tint : .clear, in: .rect(cornerRadius: 9))
                .overlay {
                    if cursor == day && !selected {
                        RoundedRectangle(cornerRadius: 9).strokeBorder(palette.accent, lineWidth: 1.5)
                    } else if isToday && !selected {
                        RoundedRectangle(cornerRadius: 9).strokeBorder(palette.accent)
                    }
                }
                .overlay(alignment: .bottom) {
                    if marked {
                        Circle().fill(selected ? palette.onAccent : palette.accent)
                            .frame(width: 3, height: 3).padding(.bottom, 3)
                    }
                }
                .frame(maxWidth: .infinity).contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { inside in
            if inside { hoveredDay = day }
            else if hoveredDay == day { hoveredDay = nil }
        }
        .accessibilityLabel(label)
        .accessibilityValue(value)
        .accessibilityIdentifier("\(identifier).day.\(day.day)")
        .accessibilityAddTraits(selected ? [.isSelected] : [])
    }
}
