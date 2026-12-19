import SwiftUI
import MorrowCore

struct SchedulingReminderFields: View {
    let session: ShellSession
    @Bindable var workspace: SchedulingWorkspace
    @Environment(\.colorScheme) private var scheme
    @Environment(\.morrowTextScale) private var scale

    private var timed: [MorrowOption<EventReminder?>] {
        let rules: [EventReminder?] = [nil, .off, .minutesBefore(0), .minutesBefore(5), .minutesBefore(15),
                                       .minutesBefore(30), .minutesBefore(60), .minutesBefore(1440)]
        let lead = session.attention?.leadMinutes ?? 0
        let defaultText = inactiveReason == nil ? EventReminder.minutesBefore(lead).label : "Off"
        return rules.map { MorrowOption($0, $0?.label ?? "Default · " + defaultText) }
    }
    private static let days: [MorrowOption<Int?>] = [MorrowOption(nil, "None")] + [0, 1, 2, 7].map {
        MorrowOption($0, EventReminder.dayLabel($0))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            if workspace.allDay {
                let stacked = scale > 1.3
                let layout = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
                                     : AnyLayout(HStackLayout(alignment: .top, spacing: 8))
                layout {
                    MorrowPicker("Remind me on this Mac", selection: $workspace.reminderDaysBefore,
                                 options: Self.days, systemImage: "bell")
                        .accessibilityIdentifier("schedule.reminder")
                    if workspace.reminderDaysBefore != nil {
                        ComposerTimeField(title: "Time (24-hour)", text: $workspace.reminderClock,
                                          identifier: "schedule.reminder-time")
                            .frame(width: stacked ? nil : 108 * scale)
                    }
                }
            } else {
                MorrowPicker("Remind me on this Mac", selection: $workspace.timedReminder,
                             options: timed, systemImage: "bell")
                    .accessibilityIdentifier("schedule.reminder")
            }
            if let issue = workspace.form.reminderIssue {
                Label(issue, systemImage: "exclamationmark.circle")
                    .morrowFont(11).foregroundStyle(Palette(scheme).warning)
            } else if let rule = workspace.form.localReminder, rule != .off {
                if let span = workspace.range.span, let fire = rule.fireDate(for: span), fire < Date.now {
                    Text("This reminder time has passed.").morrowFont(11).foregroundStyle(Palette(scheme).warning)
                }
                if !workspace.calendarIsSelected {
                    HStack {
                        Text("Select this calendar to receive alerts.").foregroundStyle(Palette(scheme).muted)
                        Spacer(minLength: 4)
                        Button("Calendars") { session.requestSettings(.calendarSettings) }.buttonStyle(.borderless)
                    }
                    .morrowFont(11, weight: .medium)
                } else if let reason = inactiveReason {
                    HStack {
                        Text(reason).foregroundStyle(Palette(scheme).muted)
                        Spacer(minLength: 4)
                        Button("Settings") { session.requestSettings(.notifications) }.buttonStyle(.borderless)
                    }
                    .morrowFont(11, weight: .medium)
                }
            }
        }
    }

    private var inactiveReason: String? {
        guard let alerts = session.attention else { return "Meeting reminders are unavailable." }
        if alerts.paused { return "Meeting reminders are paused." }
        if alerts.fullScreen { return nil }
        if !alerts.systemEnabled { return "Turn on meeting reminders to receive alerts." }
        if !alerts.notificationsAllowed { return alerts.notificationStatusText }
        return nil
    }
}
