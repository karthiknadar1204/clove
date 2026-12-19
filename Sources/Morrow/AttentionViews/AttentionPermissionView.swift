import SwiftUI

struct AttentionPermissionView: View {
    let session: ShellSession
    @Bindable var workspace: AttentionWorkspace

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            HeadingView(title: "System reminders are off.", subtitle: "Your agenda and join buttons still work.")
            NoteView(text: "System Settings → Notifications → Morrow → Allow notifications", warning: true)
            DetailPair(label: "Permission", value: workspace.notificationStatusText)
                .accessibilityIdentifier("attention.permission-status")
            Button("Open notification settings", systemImage: "arrow.up.right") { workspace.openNotificationSettings() }
                .buttonStyle(MorrowButtonStyle(primary: true)).accessibilityIdentifier("attention.open-notification-settings")
            Button("Review reminder settings") { session.request(.notifications) }
                .buttonStyle(MorrowButtonStyle()).accessibilityIdentifier("attention.review-settings")
            NoteView(text: "Full-screen reminders have a separate opt-in in Reminder preferences. macOS Focus and notification settings control system delivery.")
            Button("Back to day") { session.request(.today) }.buttonStyle(MorrowButtonStyle(quiet: true))
            if let message = workspace.message { NoteView(text: message).accessibilityIdentifier("attention.message") }
        }.padding(.top, 3)
    }
}
