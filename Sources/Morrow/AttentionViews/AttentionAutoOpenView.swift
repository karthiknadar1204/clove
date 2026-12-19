import SwiftUI
import MorrowCore

struct AttentionAutoOpenView: View {
    let session: ShellSession
    @Bindable var workspace: AttentionWorkspace

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let deadline = workspace.autoOpenDeadline {
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    let now = workspace.usesControlledClock ? workspace.now : context.date
                    VStack(alignment: .leading, spacing: 11) {
                        HeadingView(title: "Opening Google Meet", subtitle: workspace.openingDestinationText)
                        Text(AttentionText.countdown(to: deadline, now: now))
                            .morrowFont(48, weight: .light, design: .rounded).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
                            .accessibilityLabel("Opening in " + String(max(0, Int(ceil(deadline.timeIntervalSince(now))))) + " seconds")
                            .accessibilityIdentifier("attention.auto-countdown")
                        if let event = workspace.current { AttentionEventHeading(event: event, privateTitles: session.privateTitles || workspace.previewPrivateTitles) }
                        Button("Cancel automatic opening") { workspace.cancelAutomaticOpen() }
                            .buttonStyle(MorrowButtonStyle(primary: true)).accessibilityIdentifier("attention.cancel-auto-open")
                    }
                }
            } else if let calendar = selectedCalendar {
                HeadingView(title: "Open these calls automatically?", subtitle: calendar.label)
                NoteView(text: "Morrow opens Meet links at the scheduled start. Google may still ask you to sign in or join.")
                DetailPair(label: "Browser", value: workspace.openingDestinationText)
                Toggle("Show a 10-second cancel countdown", isOn: $workspace.cancelCountdown)
                    .onChange(of: workspace.cancelCountdown) { workspace.preferencesChanged() }
                    .accessibilityIdentifier("attention.cancel-countdown-setting")
                Text("You can stop a call from opening. Manual joining remains available.").morrowFont(11).foregroundStyle(.secondary)
                Button("Enable for this calendar") { workspace.confirmAutoOpen() }
                    .buttonStyle(MorrowButtonStyle(primary: true)).disabled(workspace.isBusy)
                    .accessibilityLabel("Enable automatic opening for " + calendar.label)
                    .accessibilityIdentifier("attention.confirm-auto-open")
                Button("Keep manual joining") { workspace.keepManual() }
                    .buttonStyle(MorrowButtonStyle()).accessibilityIdentifier("attention.keep-manual")
            } else {
                HeadingView(title: "Choose a calendar first.", subtitle: "Automatic opening is optional for each calendar.")
                Button("Review reminder settings") { session.request(.notifications) }.buttonStyle(MorrowButtonStyle(primary: true))
            }
            if let message = workspace.message { NoteView(text: message).accessibilityIdentifier("attention.message") }
        }.padding(.top, 3)
    }

    private var selectedCalendar: AttentionCalendarChoice? { workspace.calendars.first { $0.id == workspace.pendingAutoCalendar } }
}
