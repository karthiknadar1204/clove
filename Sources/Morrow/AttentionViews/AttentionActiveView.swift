import SwiftUI
import MorrowCore

struct AttentionActiveView: View {
    let session: ShellSession
    @Bindable var workspace: AttentionWorkspace

    @Environment(\.morrowTextScale) private var scale

    var body: some View {
        let layout = scale > 1.3 ? AnyLayout(VStackLayout(spacing: 6)) : AnyLayout(HStackLayout(spacing: 8))
        VStack(alignment: .leading, spacing: 12) {
            if let event = activeEvent {
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    let now = workspace.usesControlledClock ? workspace.now : context.date
                    VStack(alignment: .leading, spacing: 11) {
                        Text("SCHEDULED NOW · " + AttentionText.remaining(until: event.end, now: now).uppercased())
                            .morrowFont(10, weight: .semibold).tracking(1).foregroundStyle(.secondary)
                            .accessibilityIdentifier("attention.active-time-left")
                        AttentionEventHeading(event: event, privateTitles: session.privateTitles || workspace.previewPrivateTitles)
                        layout {
                            Button("Rejoin Google Meet", systemImage: "arrow.up.right") { workspace.join() }
                                .buttonStyle(MorrowButtonStyle(primary: true)).disabled(event.meetURL == nil)
                                .accessibilityIdentifier("attention.rejoin")
                            Button("Copy link", systemImage: "square.on.square") { workspace.copyLink() }
                                .buttonStyle(MorrowButtonStyle()).disabled(event.meetURL == nil)
                                .accessibilityIdentifier("attention.copy-link")
                        }
                        Text("Time remaining follows the scheduled calendar interval.").morrowFont(11).foregroundStyle(.secondary)
                    }
                }
                if let next = workspace.next, next.id != event.id {
                    Divider()
                    Text("UP NEXT").morrowFont(10, weight: .semibold).tracking(1).foregroundStyle(.secondary)
                    AttentionEventHeading(event: next, privateTitles: session.privateTitles || workspace.previewPrivateTitles)
                    Button("View next meeting") { workspace.showCurrent(eventID: next.id) }
                        .buttonStyle(MorrowButtonStyle(quiet: true)).accessibilityIdentifier("attention.view-next")
                }
            } else {
                HeadingView(title: "No meeting in progress", subtitle: "No meeting is scheduled right now. Your upcoming events remain in the agenda.")
            }
            Button("Back to day") { session.request(.today) }.buttonStyle(MorrowButtonStyle())
                .accessibilityIdentifier("attention.active-back")
            if let message = workspace.message { NoteView(text: message).accessibilityIdentifier("attention.message") }
        }.padding(.top, 3)
    }

    private var activeEvent: AttentionEvent? {
        if let current = workspace.current, !current.isAllDay, current.start <= workspace.now, current.end > workspace.now { return current }
        return workspace.ongoing
    }
}
