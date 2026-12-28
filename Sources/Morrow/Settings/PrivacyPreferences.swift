import SwiftUI

struct PrivacyPreferences: View {
    let session: ShellSession
    let workspace: LocalWorkspace

    var body: some View {
        HeadingView(title: "Privacy", subtitle: "What Morrow stores on this Mac and shares with connected services.")
        PreferenceGroup(title: "On this Mac") {
            Label("Calendar data & preferences", systemImage: "internaldrive")
                .morrowFont(13, weight: .medium)
            PreferenceCaption(text: "Calendar copies, hidden events, drafts and saved links stay on this Mac after you disconnect. The local database and its backups use macOS file permissions without additional encryption.")
            PreferenceCaption(text: "Google credentials and your Dodo key have separate Keychain entries. Preferences use macOS settings. See the privacy policy for removal steps.")
            PreferenceActions {
                Button("Show local data files", systemImage: "folder", action: workspace.revealData)
                Button("Calendar privacy settings", systemImage: "arrow.up.right", action: workspace.showPrivacySettings)
            }
            .buttonStyle(MorrowButtonStyle())
        }
        PreferenceGroup(title: "Connected services") {
            Label("Calendars & reminders", systemImage: "calendar")
            PreferenceCaption(text: "Google receives requests to read selected calendars and create Meet links. Confirmed changes go to your chosen Google or Apple calendar. Google handles invitations. Apple Calendar and Reminders can sync separately. Reminders needs its own permission.")
            Divider()
            Label("License verification", systemImage: "key")
            PreferenceCaption(text: "Dodo receives your key, the label “Morrow Mac” and an activation reference. Calendar data stays separate.")
            Divider()
            Label("Opening meetings", systemImage: "globe")
            PreferenceCaption(text: "Morrow reads available Chrome profiles on this Mac. Opening a meeting sends its link to the browser or profile you choose.")
            PreferenceActions {
                Link(destination: MorrowLinks.privacyPolicy) {
                    Label("Privacy policy", systemImage: "arrow.up.right")
                }
                Link(destination: MorrowLinks.terms) {
                    Label("Terms", systemImage: "arrow.up.right")
                }
                Link(destination: MorrowLinks.support) {
                    Label("Support", systemImage: "arrow.up.right")
                }
            }
            .buttonStyle(MorrowButtonStyle())
        }
        PreferenceGroup(title: "Visibility") {
            PreferenceCaption(text: "Alerts are scheduled on this Mac. Automatic Meet opening requires your permission for each calendar. Hide titles in Appearance to keep them out of the menu bar and alerts.")
            PreferenceLink(title: "Title privacy", symbol: "eye.slash", value: session.privateTitles ? "Private" : "Visible") {
                session.requestSettings(.appearance)
            }
            Divider()
            PreferenceLink(title: "Redacted diagnostics", symbol: "waveform.path.ecg", value: "Review") {
                session.requestSettings(.diagnostics)
            }
        }
    }
}
