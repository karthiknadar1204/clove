#if DEBUG
import SwiftUI
import MorrowCore

struct CallPreview: View {
    let screen: ScreenID
    @Bindable var session: ShellSession

    var body: some View {
        VStack(alignment: .leading, spacing: 19) {
            if screen == .instant {
                Label("AN IMPROMPTU CONVERSATION", systemImage: "video").font(.caption).foregroundStyle(.secondary)
                HeadingView(title: "Good conversations\nstart with a link.", subtitle: "Choose a provider. We will take care of the link.")
                Picker("Provider", selection: $session.provider) {
                    ForEach(ProviderKind.allCases) { Text($0.rawValue).tag($0) }
                }.pickerStyle(.segmented)
                DetailPair(label: "Host account", value: "Work · Sample account")
                NoteView(text: "Creates a call link without adding a calendar event or sending invitations.")
                Button("Create meeting link") { session.unavailable("Creating a meeting link", phase: session.provider == .google ? 6 : 7) }.buttonStyle(MorrowButtonStyle(primary: true))
                Button("Use saved links") { session.request(.rooms) }.buttonStyle(MorrowButtonStyle(quiet: true))
            } else if screen == .generating {
                HeadingView(title: "Creating your \(session.provider.rawValue) link…", subtitle: "Example of an operation in progress.")
                ProgressView().frame(maxWidth: .infinity).padding(24)
                Button("Creating…") {}.disabled(true).buttonStyle(MorrowButtonStyle(primary: true))
                NoteView(text: "Layout preview only. No meeting request is running.")
            } else if screen == .creationError {
                HeadingView(title: "Your account needs a moment.", subtitle: "The example authorization expired before a link could be created.")
                NoteView(text: "No calendar invitation was requested. An unknown outcome must be checked before retrying.", warning: true)
                Button("Reconnect account") { session.request(.reconnect) }.buttonStyle(MorrowButtonStyle(primary: true))
                Button("Choose another provider") { session.request(.instant) }.buttonStyle(MorrowButtonStyle())
            } else {
                HeadingView(title: screen == .created ? "Your link is ready." : "Opening the right call.", subtitle: "\(session.provider.rawValue) · Work account · sample state")
                NoteView(text: "meet.google.com/sample-room")
                if screen == .opening { NoteView(text: "Opening a URL does not prove attendance or which account the provider uses.") }
                HStack {
                    Button("Copy link") { session.unavailable("Copying a meeting link", phase: 4) }.buttonStyle(MorrowButtonStyle(primary: true))
                    Button("Open meeting") { session.unavailable("Opening a meeting", phase: 4) }.buttonStyle(MorrowButtonStyle())
                }
                Button(screen == .created ? "Save as a room" : "Change destination") { session.request(screen == .created ? .roomEditor : .routing) }.buttonStyle(MorrowButtonStyle(quiet: true))
                Button("Back to my day") { session.request(.today) }.buttonStyle(MorrowButtonStyle(quiet: true))
            }
        }.padding(.top, 8)
    }
}
#endif
