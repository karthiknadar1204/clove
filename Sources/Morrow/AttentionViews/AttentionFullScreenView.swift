import SwiftUI
import MorrowCore

struct AttentionFullScreenView: View {
    let session: ShellSession
    @Bindable var workspace: AttentionWorkspace
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        ZStack {
            Palette(scheme).paper.ignoresSafeArea()
            VStack(spacing: 20) {
                ScrollView {
                    VStack(alignment: .center, spacing: 24) {
                        Image(systemName: "circle.hexagongrid").font(.system(size: 34, weight: .light))
                            .foregroundStyle(Palette(scheme).accent).accessibilityHidden(true)
                        if let event = workspace.current {
                            if event.isAllDay {
                                Text("ALL-DAY REMINDER")
                                    .morrowFont(11, weight: .semibold).tracking(1).foregroundStyle(Palette(scheme).muted)
                            } else {
                                countdown(event)
                            }
                            AttentionEventHeading(event: event, privateTitles: session.privateTitles || workspace.previewPrivateTitles)
                            VStack(spacing: 12) {
                                if !event.isAllDay {
                                    Button("Join meeting", systemImage: "arrow.up.right") { workspace.join() }
                                        .buttonStyle(MorrowButtonStyle(primary: true)).disabled(event.meetURL == nil)
                                        .accessibilityIdentifier("attention.full-join")
                                }
                                Button("Snooze \(workspace.snoozeMinutes) \(workspace.snoozeMinutes == 1 ? "minute" : "minutes")") { workspace.snooze() }
                                    .buttonStyle(MorrowButtonStyle(expands: true)).accessibilityIdentifier("attention.full-snooze")
                                Button(event.isAllDay ? "Show event details" : "Show meeting details") { workspace.showDetails() }
                                    .buttonStyle(MorrowButtonStyle(primary: event.isAllDay, quiet: !event.isAllDay))
                                    .accessibilityIdentifier("attention.full-details")
                            }
                        } else {
                            HeadingView(title: "Your reminder is up to date.", subtitle: "This meeting is no longer available for an alert.")
                        }
                    }.frame(maxWidth: 440).padding(36).frame(maxWidth: .infinity)
                }.frame(maxHeight: 700)
                Button("Dismiss · Esc") { workspace.dismiss() }.buttonStyle(MorrowButtonStyle(quiet: true))
                    .accessibilityIdentifier("attention.full-dismiss")
            }.padding(.bottom, 24)
        }
        .foregroundStyle(Palette(scheme).ink)
        .environment(\.morrowTextScale, session.textScale)
    }

    private func countdown(_ event: AttentionEvent) -> some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let now = workspace.usesControlledClock ? workspace.now : context.date
            VStack(spacing: 18) {
                Text(AttentionText.lead(to: event.start, now: now).uppercased())
                    .morrowFont(11, weight: .semibold).tracking(1).foregroundStyle(Palette(scheme).muted)
                Text(AttentionText.countdown(to: event.start, now: now))
                    .morrowFont(66, weight: .light, design: .rounded).monospacedDigit()
                    .foregroundStyle(Palette(scheme).accent)
                    .accessibilityLabel(AttentionText.lead(to: event.start, now: now))
                    .accessibilityIdentifier("attention.full-countdown")
            }
        }
    }
}
