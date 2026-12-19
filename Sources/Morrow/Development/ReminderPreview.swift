#if DEBUG
import SwiftUI
import MorrowCore

struct ReminderPreview: View {
    let screen: ScreenID
    let session: ShellSession
    @State private var cancelCountdown = true

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            if screen == .notificationBlocked {
                HeadingView(title: "System reminders are off.", subtitle: "Your agenda and join buttons still work.")
                NoteView(text: "System Settings → Notifications → Morrow → Allow notifications", warning: true)
                Button("Review reminder settings") { session.request(.notifications) }.buttonStyle(MorrowButtonStyle(primary: true))
            } else if screen == .autoOpen {
                HeadingView(title: "Open Work calls automatically?", subtitle: "At the start time, Morrow will open the meeting in the chosen destination.")
                NoteView(text: "The provider may still show sign-in, camera preview, or a waiting room.")
                Toggle("Show a 10-second cancel countdown", isOn: $cancelCountdown)
                Button("Keep manual joining") { session.request(.notifications) }.buttonStyle(MorrowButtonStyle())
                Button("Enable for Work") { session.unavailable("Automatic call opening", phase: 9) }.buttonStyle(MorrowButtonStyle(primary: true))
            } else {
                Text("MEETING STARTS IN 2 MINUTES").font(.caption).foregroundStyle(.secondary)
                if screen == .fullAlert || screen == .privateAlert {
                    Text("02:00").morrowFont(64, weight: .light, design: .rounded).monospacedDigit()
                }
                HeadingView(title: screen == .privateAlert ? "Your meeting is about to start." : "Design sync", subtitle: "Google Meet · Work · sample reminder")
                Button("Join meeting", systemImage: "arrow.up.right") { session.unavailable("Joining from a reminder", phase: 9) }.buttonStyle(MorrowButtonStyle(primary: true))
                Button("Snooze 2 minutes") { session.unavailable("Occurrence-aware reminder snooze", phase: 9) }.buttonStyle(MorrowButtonStyle())
                Button("Show meeting details") { session.request(.event) }.buttonStyle(MorrowButtonStyle(quiet: true))
                NoteView(text: "Native reminder layout preview. No system notification or full-screen alert was scheduled.")
            }
            Button("Dismiss") { session.request(.today) }.buttonStyle(MorrowButtonStyle(quiet: true))
        }.padding(.vertical, 16)
    }
}
#endif
