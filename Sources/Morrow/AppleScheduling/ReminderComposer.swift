import SwiftUI
import MorrowCore

struct ReminderComposer: View {
    @Bindable var workspace: RemindersWorkspace
    let back: () -> Void
    @State private var moreOptions = false
    @Environment(\.morrowTextScale) private var scale
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            FormField(title: "Reminder title", text: $workspace.draft.title, identifier: "reminders.title", placeholder: "What do you need to do?")
            ReminderListPicker(workspace: workspace)
            ComposerGroup {
                Toggle(isOn: $workspace.hasDueDate) {
                    Label("Due date and time", systemImage: "calendar.badge.clock")
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .morrowFont(12, weight: .medium)
                .toggleStyle(.switch)
                .controlSize(.small)
                .padding(.vertical, 8)
                .accessibilityIdentifier("reminders.has-due")
                if workspace.hasDueDate {
                    dueFields
                    if workspace.unavailableTime {
                        Text("The clocks skip this time. Choose another time.")
                            .morrowFont(11).foregroundStyle(Palette(scheme).warning)
                    }
                    Label(workspace.draft.timeZoneID, systemImage: "globe")
                        .morrowFont(11).foregroundStyle(.secondary).padding(.vertical, 7)
                }
                Divider()
                ComposerAction(title: "More options", symbol: "slider.horizontal.3",
                               accessory: moreOptions ? "chevron.up" : "chevron.down") {
                    moreOptions.toggle()
                }
                .accessibilityValue(moreOptions ? "Expanded" : "Collapsed")
            }
            if moreOptions { additionalFields }
            Button("Review reminder") { workspace.review() }
                .buttonStyle(MorrowButtonStyle(primary: true))
                .disabled(!workspace.canReview).accessibilityIdentifier("reminders.review")
            Button("Back to reminders", action: back).buttonStyle(MorrowButtonStyle(quiet: true))
        }
        .disabled(workspace.isBusy)
    }

    private var dueFields: some View {
        let stacked = scale > 1.2
        let layout = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
                             : AnyLayout(HStackLayout(alignment: .top, spacing: 10))
        return layout {
            VStack(alignment: .leading, spacing: 4) {
                Text("Date").morrowFont(11, weight: .medium).foregroundStyle(Palette(scheme).muted)
                ComposerDateField(title: "Due date", selection: $workspace.dueDay, includesTime: false, identifier: "reminders.due")
                    .environment(\.timeZone, TimeZone(identifier: workspace.draft.timeZoneID) ?? .current)
            }
            ComposerTimeField(title: "Time (24-hour)", text: $workspace.dueTime, identifier: "reminders.due.time")
                .frame(width: stacked ? nil : 116 * scale)
        }
    }

    @ViewBuilder private var additionalFields: some View {
        FormField(title: "Notes", text: $workspace.draft.notes, identifier: "reminders.notes", placeholder: "Add a note")
        MorrowPicker("Priority", selection: $workspace.draft.priority,
                     options: [MorrowOption(0, "None"), MorrowOption(1, "High"), MorrowOption(5, "Medium"), MorrowOption(9, "Low")],
                     systemImage: "flag")
            .accessibilityIdentifier("reminders.priority")
        if workspace.hasDueDate {
            let frequencyOptions = RecurrenceRule.Frequency.allCases.map { MorrowOption($0.rawValue, $0.rawValue.capitalized) }
            MorrowPicker("Repeat", selection: $workspace.repeatFrequency,
                         options: [MorrowOption("none", "Does not repeat")] + frequencyOptions, systemImage: "repeat")
                .accessibilityIdentifier("reminders.repeat")
            if workspace.repeatFrequency != "none" {
                Stepper("End after \(workspace.repeatCount) occurrences", value: $workspace.repeatCount, in: 2...100)
                Text("Use Apple Reminders to manage individual repeats.")
                    .morrowFont(11).foregroundStyle(.secondary)
            }
        }
    }
}
