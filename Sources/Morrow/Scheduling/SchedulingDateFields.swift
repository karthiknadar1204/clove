import SwiftUI
import MorrowCore

struct SchedulingDateFields: View {
    @Bindable var workspace: SchedulingWorkspace
    @Environment(\.timeZone) private var timeZone
    @Environment(\.colorScheme) private var scheme
    @Environment(\.morrowTextScale) private var scale
    private var palette: Palette { Palette(scheme) }

    var body: some View {
        let range = workspace.range
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Text(workspace.allDay ? "Dates" : "Date & time · 24-hour")
                    .morrowFont(11, weight: .medium).foregroundStyle(palette.muted)
                Spacer()
                Toggle("All day", isOn: $workspace.allDay)
                    .toggleStyle(.switch)
                    .controlSize(.small)
                    .accessibilityIdentifier("schedule.all-day")
            }
            endpoint("Starts", day: $workspace.date, clock: $workspace.clock, isStart: true)
            endpoint("Ends", day: $workspace.endDay, clock: $workspace.endClock, isStart: false)
            if let span = range.span {
                HStack(spacing: 6) {
                    Text("Duration").foregroundStyle(palette.muted)
                    Text(SchedulingRange.durationLabel(for: span))
                        .foregroundStyle(palette.accent)
                        .accessibilityIdentifier("schedule.duration-label")
                    if workspace.allDay {
                        Text("· Includes end date").foregroundStyle(palette.muted)
                    }
                }
                .morrowFont(11, weight: .medium)
                .fixedSize(horizontal: false, vertical: true)
            } else if let issue = range.issue {
                Label(issue, systemImage: "exclamationmark.circle")
                    .morrowFont(11).foregroundStyle(palette.warning)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("schedule.range-warning")
            }
            if !workspace.isEditing, LocalDay(containing: workspace.date, in: timeZone) < LocalDay(containing: .now, in: timeZone) {
                HStack {
                    Label("This date is in the past.", systemImage: "clock.arrow.circlepath")
                        .morrowFont(11).foregroundStyle(palette.warning)
                    Spacer()
                    Button("Use today") { workspace.date = .now }.buttonStyle(.borderless)
                }
            }
            choices("Start", values: range.ambiguousStarts, selection: workspace.chosenStart, action: workspace.chooseAmbiguousStart)
            choices("End", values: range.ambiguousEnds, selection: workspace.chosenEnd, action: workspace.chooseAmbiguousEnd)
        }
    }

    private func endpoint(_ label: String, day: Binding<Date>, clock: Binding<String>, isStart: Bool) -> some View {
        let stacked = scale > 1.2
        let layout = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
                             : AnyLayout(HStackLayout(alignment: .top, spacing: 8))
        let name = isStart ? "Start" : "End"
        return layout {
            Text(label).morrowFont(12, weight: .medium).foregroundStyle(palette.ink)
                .frame(width: stacked ? nil : 44, height: stacked ? nil : 34, alignment: .leading)
                .accessibilityHidden(true)
            ComposerDateField(title: name + " date", selection: day, includesTime: false,
                              identifier: isStart ? "schedule.date" : "schedule.last-day")
            if !workspace.allDay {
                ComposerTimeField(title: name + " (24-hour)", text: clock,
                                  identifier: isStart ? "schedule.time" : "schedule.end-time", showsTitle: stacked)
                    .frame(width: stacked ? nil : 80 * scale)
            }
        }
    }

    @ViewBuilder private func choices(_ name: String, values: [Date], selection: Date?, action: @escaping (Date) -> Void) -> some View {
        if !values.isEmpty {
            Text(name + " time occurs twice").morrowFont(11, weight: .medium)
            ForEach(values, id: \.self) { date in
                let seconds = timeZone.secondsFromGMT(for: date)
                let offset = String(format: "UTC%@%02d:%02d", seconds < 0 ? "−" : "+", abs(seconds) / 3600, abs(seconds) % 3600 / 60)
                Button {
                    action(date)
                } label: {
                    Label(ClockTime.display(date, in: timeZone) + " · " + offset,
                          systemImage: date == selection ? "checkmark.circle.fill" : "circle")
                }
                .buttonStyle(MorrowButtonStyle())
                .accessibilityValue(date == selection ? "Selected" : "Not selected")
            }
        }
    }
}
