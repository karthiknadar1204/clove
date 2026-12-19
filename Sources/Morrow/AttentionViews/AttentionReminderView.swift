import SwiftUI
import MorrowCore

struct AttentionReminderView: View {
    let screen: ScreenID
    let session: ShellSession
    @Bindable var workspace: AttentionWorkspace

    @Environment(\.morrowTextScale) private var scale

    var body: some View {
        let layout = scale > 1.3 ? AnyLayout(VStackLayout(spacing: 6)) : AnyLayout(HStackLayout(spacing: 8))
        VStack(alignment: .leading, spacing: 12) {
            if let event = workspace.current {
                TimelineView(.animation(minimumInterval: 1, paused: event.isAllDay)) { context in
                    let now = workspace.usesControlledClock ? workspace.now : context.date
                    VStack(alignment: .leading, spacing: 11) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(event.isAllDay ? "ALL-DAY REMINDER" : AttentionText.lead(to: event.start, now: now).uppercased())
                                .morrowFont(10, weight: .semibold).tracking(1).foregroundStyle(.secondary)
                                .accessibilityIdentifier("attention.lead-label")
                            Spacer()
                            Button("Dismiss") { workspace.dismiss() }.buttonStyle(MorrowButtonStyle(quiet: true))
                                .accessibilityIdentifier("attention.dismiss")
                        }
                        if screen == .privateAlert && !event.isAllDay {
                            Text(AttentionText.countdown(to: event.start, now: now))
                                .morrowFont(48, weight: .light, design: .rounded).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
                                .accessibilityLabel(AttentionText.lead(to: event.start, now: now))
                                .accessibilityIdentifier("attention.countdown")
                        }
                        AttentionEventHeading(event: event, privateTitles: hideTitle)
                        layout {
                            if event.isAllDay {
                                Button("Show event details", systemImage: "calendar") { workspace.showDetails() }
                                    .buttonStyle(MorrowButtonStyle(primary: true))
                                    .accessibilityIdentifier("attention.details")
                            } else {
                                Button("Join meeting", systemImage: "arrow.up.right") { workspace.join() }
                                    .buttonStyle(MorrowButtonStyle(primary: true)).disabled(event.meetURL == nil)
                                    .accessibilityIdentifier("attention.join")
                            }
                            Button("Snooze \(workspace.snoozeMinutes) \(workspace.snoozeMinutes == 1 ? "minute" : "minutes")") { workspace.snooze() }
                                .buttonStyle(MorrowButtonStyle(expands: true))
                                .accessibilityIdentifier("attention.snooze")
                        }
                        if !event.isAllDay, event.meetURL == nil { NoteView(text: "There is no Google Meet link on this event. You can open its details below.") }
                        Button("Mute this occurrence", systemImage: "bell.slash") { workspace.mute() }
                            .buttonStyle(MorrowButtonStyle(quiet: true)).accessibilityIdentifier("attention.mute")
                        if !event.isAllDay {
                            Button("Show meeting details") { workspace.showDetails() }
                                .buttonStyle(MorrowButtonStyle(quiet: true)).accessibilityIdentifier("attention.details")
                        }
                        if !event.fresh { NoteView(text: "Calendar data may be out of date.", warning: true) }
                    }
                }
            } else {
                HeadingView(title: "No upcoming reminder", subtitle: "There is no meeting reminder to show. Your agenda and manual joining are ready when you need them.")
                Button("Back to meetings") { session.request(.today) }.buttonStyle(MorrowButtonStyle(primary: true))
            }
            if let message = workspace.message { NoteView(text: message).accessibilityIdentifier("attention.message") }
        }.padding(.top, 3)
    }

    private var hideTitle: Bool { session.privateTitles || workspace.previewPrivateTitles || screen == .privateAlert }
}
