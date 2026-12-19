import SwiftUI
import MorrowCore

struct AttentionPreferencesView: View {
    let session: ShellSession
    @Bindable var workspace: AttentionWorkspace
    @Environment(\.morrowTextScale) private var scale

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HeadingView(title: "Reminders")
            PreferenceGroup(title: "Meeting alerts") {
                VStack(alignment: .leading, spacing: 3) {
                    PreferenceSwitch(title: "System meeting reminders", isOn: systemEnabled)
                        .disabled(workspace.isBusy)
                        .accessibilityIdentifier("attention.system-enabled")
                    PreferenceCaption(text: workspace.notificationStatusText + " · Delivery follows Focus and notification settings.")
                        .accessibilityIdentifier("attention.notification-status")
                    if workspace.systemEnabled && !workspace.notificationsAllowed {
                        Button("Review notification permission") { session.request(.notificationBlocked) }
                            .buttonStyle(.link).accessibilityIdentifier("attention.permission-repair")
                    }
                }
                Divider()
                timing
                Divider()
                PreferenceSwitch(title: "Play a sound", isOn: $workspace.sound)
                    .onChange(of: workspace.sound) { workspace.preferencesChanged() }
                    .accessibilityIdentifier("attention.sound")
                Divider()
                PreferenceSwitch(title: "Full-screen reminder", isOn: $workspace.fullScreen)
                    .onChange(of: workspace.fullScreen) { workspace.preferencesChanged() }
                    .accessibilityIdentifier("attention.full-screen-enabled")
                Divider()
                PreferenceSwitch(title: "Pause meeting alerts", isOn: $workspace.paused)
                    .onChange(of: workspace.paused) { workspace.preferencesChanged() }
                    .accessibilityIdentifier("attention.pause")
            }
            if workspace.isBusy { ProgressView("Updating preferences").controlSize(.small) }
            if let message = workspace.message {
                NoteView(text: message, warning: !workspace.notificationsAllowed && workspace.systemEnabled)
                    .accessibilityIdentifier("attention.message")
            }
            PreferenceGroup(title: "Preview alerts") {
                PreferenceActions {
                    Button("Compact", systemImage: "rectangle.inset.filled") { workspace.preview() }
                        .accessibilityLabel("Preview small alert")
                        .accessibilityIdentifier("attention.preview-small")
                    Button("Full screen", systemImage: "arrow.up.left.and.arrow.down.right") { workspace.previewFullScreen() }
                        .accessibilityLabel("Preview full-screen alert")
                        .accessibilityIdentifier("attention.preview-full")
                    Button("Hidden title", systemImage: "eye.slash") { workspace.preview(privateTitles: true) }
                        .accessibilityLabel("Preview hidden-title alert")
                        .accessibilityIdentifier("attention.preview-private")
                }
                .buttonStyle(MorrowButtonStyle())
            }
            PreferenceGroup(title: "Automatic opening") {
                PreferenceCaption(text: "Choose which calendars can open Meet links in your saved browser at the meeting start time.")
                if workspace.calendars.isEmpty {
                    Button("Choose calendars") { session.requestSettings(.calendarSettings) }.buttonStyle(MorrowButtonStyle())
                }
                ForEach(workspace.calendars) { calendar in
                    Divider()
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(calendar.label).morrowFont(12.5, weight: .medium)
                                .fixedSize(horizontal: false, vertical: true)
                            PreferenceCaption(text: calendar.autoOpen ? "Automatic opening on" : "Manual joining")
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        if calendar.autoOpen {
                            Button("Turn off") { workspace.disableAutoOpen(calendarID: calendar.id) }
                                .accessibilityLabel("Turn off automatic opening for " + calendar.label)
                                .accessibilityIdentifier("attention.disable-auto-open")
                        } else {
                            Button("Set up…") { workspace.requestAutoOpen(calendarID: calendar.id) }
                                .accessibilityLabel("Set up automatic opening for " + calendar.label)
                                .accessibilityIdentifier("attention.setup-auto-open")
                        }
                    }
                    .buttonStyle(MorrowButtonStyle())
                }
            }
        }
    }

    private var timing: some View {
        let layout = scale > 1.35 ? AnyLayout(VStackLayout(spacing: 12)) : AnyLayout(HStackLayout(alignment: .top, spacing: 12))
        return layout {
            MorrowPicker("Remind before", selection: $workspace.leadMinutes, options: AttentionPreferences.leadTimes.map {
                MorrowOption($0, $0 == 0 ? "At start" : "\($0) minutes")
            }, systemImage: "clock")
            .accessibilityIdentifier("attention.lead-minutes")
            .onChange(of: workspace.leadMinutes) { workspace.preferencesChanged() }
            MorrowPicker("Default snooze", selection: $workspace.snoozeMinutes, options: AttentionPreferences.snoozeTimes.map {
                MorrowOption($0, $0 == 1 ? "1 minute" : "\($0) minutes")
            }, systemImage: "zzz")
            .accessibilityIdentifier("attention.snooze-minutes")
            .onChange(of: workspace.snoozeMinutes) { workspace.preferencesChanged() }
        }
    }

    private var systemEnabled: Binding<Bool> {
        Binding(get: { workspace.systemEnabled }, set: { enabled in Task { await workspace.setSystemEnabled(enabled) } })
    }
}
