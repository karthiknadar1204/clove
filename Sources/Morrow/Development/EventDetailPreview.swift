#if DEBUG
import SwiftUI
import MorrowCore

struct EventDetailPreview: View {
    let screen: ScreenID
    @Bindable var session: ShellSession

    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            HeadingView(title: screen == .noLink ? "Pick up parcel" : screen == .readOnly ? "Quarterly review" : screen == .savedDetails ? session.model.meetingDraft.title : "Design sync",
                        subtitle: "Wednesday, November 18 · 10:00–10:30 · sample event")
            if screen == .noLink {
                NoteView(text: "No video call was found in this event.")
                FormField(title: "Attach a local call link", text: $session.localCallLink)
                Button("Save local link") { session.unavailable("Saving a local call link", phase: 4) }.buttonStyle(MorrowButtonStyle(primary: true))
            } else if screen == .linkChoices {
                HeadingView(title: "Which call should open?", subtitle: "Two recognized links in this sample.")
                ForEach(ProviderKind.allCases.prefix(2)) { provider in
                    Button("Join with \(provider.rawValue)", systemImage: "arrow.up.right") { session.unavailable("Opening a detected call link", phase: 4) }.buttonStyle(MorrowButtonStyle())
                }
                NoteView(text: "Ordinary URLs are labeled Open link, not Join.")
            } else {
                if screen == .readOnly { NoteView(text: "Only the organizer or a capable calendar source can change this event.") }
                HStack {
                    Button("Join meeting", systemImage: "arrow.up.right") { session.unavailable("Joining a meeting", phase: 4) }.buttonStyle(MorrowButtonStyle(primary: true))
                    Button("Copy link") { session.unavailable("Copying a meeting link", phase: 4) }.buttonStyle(MorrowButtonStyle())
                }
                VStack(spacing: 0) {
                    DetailPair(label: "When", value: "Wed, Nov 18 · 10:00–10:30")
                    DetailPair(label: "Time zone", value: "Asia/Kolkata · UTC+05:30")
                    DetailPair(label: "Calendar", value: "Work · Sample account")
                    DetailPair(label: "Organizer", value: screen == .readOnly ? "Nora · invited event" : "Maya · sample organizer")
                    DetailPair(label: "Guests", value: "Nora · Accepted\nSam · No response")
                    DetailPair(label: "Call", value: "Google Meet · Work browser route")
                }
                if screen == .savedDetails {
                    NoteView(text: "Example receipt: event saved, invitations requested. Delivery is not verified. No event has actually been created.")
                } else if screen != .readOnly {
                    HStack {
                        Button("Edit") { session.request(.editing) }
                        Button("Delete") { session.request(.delete) }
                        Button("Other call links") { session.request(.linkChoices) }
                    }.buttonStyle(MorrowButtonStyle(quiet: true))
                }
            }
            Button("Open in Calendar") { session.unavailable("Opening the source calendar", phase: 4) }.buttonStyle(MorrowButtonStyle(quiet: true))
        }.padding(.top, 8)
    }
}
#endif
