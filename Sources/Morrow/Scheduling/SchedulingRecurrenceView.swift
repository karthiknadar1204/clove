import SwiftUI
import MorrowCore

struct SchedulingRecurrenceView: View {
    @Bindable var workspace: SchedulingWorkspace
    @State private var showsPreview = false
    @Environment(\.colorScheme) private var scheme
    @Environment(\.morrowTextScale) private var scale

    var body: some View {
        let choices = RecurrenceRule.Frequency.allCases.map { MorrowOption($0.rawValue, $0.rawValue.capitalized) }
        VStack(alignment: .leading, spacing: 0) {
            MorrowPicker("Repeats", selection: $workspace.repeatFrequency,
                         options: [MorrowOption("none", "Does not repeat")] + choices, systemImage: "repeat", style: .row)
                .disabled(!workspace.canChangeRecurrence)
                .accessibilityIdentifier("schedule.repeat")
                .onChange(of: workspace.repeatFrequency) {
                    if workspace.repeatFrequency == "none" { showsPreview = false }
                }
            if workspace.repeatFrequency != "none" {
                if workspace.canChangeRecurrence { ruleFields }
                ComposerAction(title: "Next occurrences", symbol: "calendar.badge.clock",
                               accessory: showsPreview ? "chevron.up" : "chevron.down") {
                    showsPreview.toggle()
                }
                .accessibilityValue(showsPreview ? "Expanded" : "Collapsed")
                .accessibilityIdentifier("schedule.repeat-preview")
                if showsPreview { preview }
            }
        }
    }

    private var ruleFields: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Text(intervalLabel).monospacedDigit()
                Spacer()
                ComposerStepButtons(value: $workspace.repeatInterval, range: 1...99, step: 1,
                                    decrease: "Decrease repeat interval", increase: "Increase repeat interval")
                    .accessibilityIdentifier("schedule.repeat-interval")
            }
            if workspace.repeatFrequency == "weekly" { weekdays }
            Toggle(isOn: $workspace.repeatByDate) {
                Text("End on a date").frame(maxWidth: .infinity, alignment: .leading)
            }
            .toggleStyle(.switch).controlSize(.small)
            .accessibilityIdentifier("schedule.repeat-by-date")
            if workspace.repeatByDate {
                ComposerDateField(title: "Last date, included", selection: $workspace.repeatUntil,
                                  includesTime: false, identifier: "schedule.repeat-until")
            } else {
                HStack {
                    Text(workspace.repeatCount == 1 ? "After 1 occurrence" : "After \(workspace.repeatCount) occurrences")
                        .monospacedDigit()
                    Spacer()
                    ComposerStepButtons(value: $workspace.repeatCount, range: 1...1000, step: 1,
                                        decrease: "Decrease occurrences", increase: "Increase occurrences")
                        .accessibilityIdentifier("schedule.repeat-count")
                }
            }
        }
        .morrowFont(12)
        .padding(.leading, 26)
        .padding(.vertical, 5)
    }

    private var intervalLabel: String {
        let unit = switch workspace.repeatFrequency {
        case "daily": "day"
        case "weekly": "week"
        case "monthly": "month"
        case "yearly": "year"
        default: "period"
        }
        return workspace.repeatInterval == 1 ? "Every " + unit : "Every \(workspace.repeatInterval) \(unit)s"
    }

    private var weekdays: some View {
        let palette = Palette(scheme)
        let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: scale > 1.25 ? 4 : 7)
        return LazyVGrid(columns: columns, spacing: 4) {
            ForEach([2, 3, 4, 5, 6, 7, 1], id: \.self) { weekday in
                let selected = workspace.repeatWeekdays.contains(weekday)
                Button { toggleWeekday(weekday) } label: {
                    Text(Calendar.current.shortWeekdaySymbols[weekday - 1])
                        .morrowFont(12, weight: .medium)
                        .frame(maxWidth: .infinity, minHeight: 30)
                        .foregroundStyle(selected ? palette.onAccent : palette.ink)
                        .background(selected ? palette.accent : palette.soft, in: .rect(cornerRadius: 8))
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Calendar.current.weekdaySymbols[weekday - 1])
                .accessibilityValue(selected ? "Selected" : "Not selected")
                .accessibilityAddTraits(selected ? [.isSelected] : [])
                .accessibilityIdentifier("schedule.weekday.\(weekday)")
            }
        }
    }

    @ViewBuilder private var preview: some View {
        let dates = workspace.recurrenceDates
        VStack(alignment: .leading, spacing: 6) {
            if dates.isEmpty {
                NoteView(text: "Check the date, time, weekdays and end of the series to see a preview.", warning: true)
            } else {
                ForEach(dates, id: \.self) { date in
                    Text(SchedulingView.dateText(date, zone: workspace.timeZoneID, includeTime: !workspace.allDay))
                        .morrowFont(12).monospacedDigit().textSelection(.enabled)
                }
                Text(workspace.timeZoneID + " · Up to eight occurrences shown")
                    .morrowFont(11).foregroundStyle(Palette(scheme).muted)
            }
        }
        .padding(.leading, 26)
        .padding(.bottom, 9)
    }

    private func toggleWeekday(_ weekday: Int) {
        if workspace.repeatWeekdays.contains(weekday) { workspace.repeatWeekdays.remove(weekday) }
        else { workspace.repeatWeekdays.insert(weekday) }
    }
}
