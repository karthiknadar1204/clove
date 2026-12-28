import SwiftUI
import MorrowCore

struct LocalSettingsView: View {
    let screen: ScreenID
    let session: ShellSession
    let workspace: LocalWorkspace

    var body: some View {
        VStack(alignment: .leading, spacing: 19) {
            switch screen {
            case .general:
                if let attention = session.attention {
                    AttentionGeneralSettingsView(session: session, workspace: attention)
                }
            case .appearance:
                AppearancePreferences(session: session)
            case .shortcuts:
                if let shortcuts = session.shortcuts {
                    ShortcutSettingsView(session: session, shortcuts: shortcuts, conflict: false)
                }
            case .accounts:
                if let providers = session.providers {
                    ProviderConnectionView(screen: .accounts, session: session, workspace: providers, inSettings: true)
                }
            case .calendarSettings:
                CalendarPreferences(session: session, workspace: workspace)
            case .notifications:
                if let attention = session.attention {
                    AttentionPreferencesView(session: session, workspace: attention)
                }
            case .routing, .linkRules:
                if let meetings = session.meetings {
                    RoutingSettingsView(screen: screen, meetings: meetings)
                }
            case .licenseSettings:
                if let license = session.license {
                    LicensePreferences(session: session, license: license)
                }
            case .privacy:
                PrivacyPreferences(session: session, workspace: workspace)
            case .diagnostics:
                DiagnosticsPreferences(session: session, workspace: workspace)
            case .hiddenEvents:
                HiddenEventPreferences(session: session, workspace: workspace)
            case .update:
                UpdatePreferences(session: session)
            default:
                EmptyView()
            }
            if let error = workspace.actionError { NoteView(text: error, warning: true) }
        }
    }
}
