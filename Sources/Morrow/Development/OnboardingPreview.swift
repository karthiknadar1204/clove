#if DEBUG
import SwiftUI
import MorrowCore

struct OnboardingPreview: View {
    let screen: ScreenID
    let session: ShellSession
    @State private var work = true
    @State private var personal = true
    @State private var birthdays = false

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            switch screen {
            case .welcome:
                Text("MEETINGS, WITH A LITTLE BREATHING ROOM.").font(.caption).foregroundStyle(.secondary)
                HeadingView(title: "Your next meeting,\nright where you need it.", subtitle: "See your day, join the right call, and make a little space between meetings.")
                Label("Your calendar in the menu bar", systemImage: "calendar")
                Label("One clear join button", systemImage: "arrow.up.right")
                Label("Google Meet, Zoom, and Teams creation", systemImage: "video")
                NoteView(text: "Calendar events and credentials stay on your Mac. Connected providers process your requests.")
                Button("Get started") { session.request(.source) }.buttonStyle(MorrowButtonStyle(primary: true))
            case .source:
                HeadingView(title: "Bring your day along.", subtitle: "Choose where your events come from.")
                Button("Use calendars on this Mac", systemImage: "calendar") { session.request(.permission) }.buttonStyle(MorrowButtonStyle(primary: true))
                Text("iCloud, Google, Exchange, and calendars already added to macOS.").font(.caption).foregroundStyle(.secondary)
                Button("Connect Google directly") { session.request(.providerPicker) }.buttonStyle(MorrowButtonStyle())
                Button("Set up instant calls first") { session.request(.providerPicker) }.buttonStyle(MorrowButtonStyle(quiet: true))
            case .providerPicker:
                HeadingView(title: "Your calls.\nYour favorite places.", subtitle: "Connect the providers you use to host meetings.")
                ForEach(ProviderKind.allCases) { provider in
                    Button { session.provider = provider; session.request(.auth) } label: {
                        Label(provider.rawValue, systemImage: "video").frame(maxWidth: .infinity, alignment: .leading)
                    }.buttonStyle(MorrowButtonStyle())
                }
                NoteView(text: "You choose which accounts to connect. Connections can be removed at any time.")
            case .auth:
                HeadingView(title: "Finish connecting in your browser.", subtitle: "Choose the account you want to use for meetings.")
                ProgressView("Authorization layout preview").frame(maxWidth: .infinity).padding()
                NoteView(text: "No browser has been opened and no provider account is connected in this build.")
                Button("Reopen browser") { session.unavailable("Provider authorization", phase: 3) }.buttonStyle(MorrowButtonStyle(primary: true))
                Button("Cancel") { session.request(.providerPicker) }.buttonStyle(MorrowButtonStyle())
            case .calendarPick:
                HeadingView(title: "Choose what belongs here.", subtitle: "Sample calendar selection. No system calendars have been read.")
                Toggle("Work · Google · sample account", isOn: $work)
                Toggle("Personal · iCloud · sample account", isOn: $personal)
                Toggle("Birthdays · Read-only · all-day", isOn: $birthdays)
                NoteView(text: "A calendar connected more than once should appear as one source-aware copy.")
                Button("Use selected calendars") { session.unavailable("Reading selected calendars", phase: 2) }.buttonStyle(MorrowButtonStyle(primary: true))
            case .ready:
                HeadingView(title: "You’re ready for the next one.", subtitle: "An example of the completed connection screen.")
                Label("Click the menu bar item to open your day", systemImage: "cursorarrow")
                Label("Start a call without making a calendar event", systemImage: "video")
                Button("Set up reminders") { session.request(.notifications) }.buttonStyle(MorrowButtonStyle())
                Button("Open sample day") { session.request(.today) }.buttonStyle(MorrowButtonStyle(primary: true))
            case .permissionDenied:
                HeadingView(title: "Calendar access is off.", subtitle: "You can enable it when you’re ready.")
                NoteView(text: "System Settings → Privacy & Security → Calendars → Morrow", warning: true)
                Button("Use saved links") { session.request(.rooms) }.buttonStyle(MorrowButtonStyle(primary: true))
                Button("Back to source selection") { session.request(.source) }.buttonStyle(MorrowButtonStyle())
            case .reminderPermission:
                HeadingView(title: "Add your reminders?", subtitle: "This is separate from calendar access.")
                NoteView(text: "System Settings → Privacy & Security → Reminders → Morrow")
                Button("Keep meetings only") { session.request(.today) }.buttonStyle(MorrowButtonStyle())
                Button("Enable Reminders") { session.unavailable("Reminders permission", phase: 8) }.buttonStyle(MorrowButtonStyle(primary: true))
            default:
                HeadingView(title: "Let Morrow see your calendars.", subtitle: "macOS will ask for full calendar access so Morrow can display events and save edits you confirm.")
                Label("Choose which calendars appear next", systemImage: "checkmark.circle")
                Label("Create and edit supported events when you save", systemImage: "checkmark.circle")
                Button("Continue to macOS prompt") { session.unavailable("Calendar permission", phase: 2) }.buttonStyle(MorrowButtonStyle(primary: true))
            }
        }.padding(.top, 8)
    }
}
#endif
