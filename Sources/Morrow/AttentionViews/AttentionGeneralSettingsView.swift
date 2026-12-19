import SwiftUI
import MorrowCore

struct AttentionGeneralSettingsView: View {
    @Bindable var session: ShellSession
    @Bindable var workspace: AttentionWorkspace

    var body: some View {
        HeadingView(title: "General", subtitle: "Click Morrow in the menu bar to see your meetings. Start a call when you’re ready.")
        PreferenceGroup(title: "Startup & menu bar") {
            VStack(alignment: .leading, spacing: 4) {
                PreferenceSwitch(title: "Open Morrow at login", isOn: loginEnabled)
                    .disabled(workspace.isBusy)
                    .accessibilityIdentifier("attention.login-enabled")
                PreferenceActions {
                    PreferenceCaption(text: workspace.loginStatusText)
                        .accessibilityIdentifier("attention.login-status")
                    Button("Login Items", systemImage: "arrow.up.right", action: workspace.openLoginSettings)
                        .buttonStyle(.link).morrowFont(11.5)
                        .accessibilityLabel("Review login-item settings")
                        .accessibilityIdentifier("attention.login-settings")
                }
            }
            Divider()
            VStack(alignment: .leading, spacing: 4) {
                PreferenceSwitch(title: "Keep agenda open when switching apps", isOn: $session.keepAgendaPinned)
                    .accessibilityIdentifier("attention.keep-agenda-pinned")
                PreferenceCaption(text: "When pinned, use Close or click the menu bar icon to dismiss the agenda.")
            }
        }
        PreferenceGroup(title: "Meeting setup") {
            let accounts = session.providers?.connections.filter(\.isActive) ?? []
            let calendars = session.local?.calendars ?? []
            let rules = session.meetings?.preferences.rules.count ?? 0
            VStack(spacing: 5) {
                PreferenceLink(title: "Google accounts", symbol: "person.crop.circle", value: accountSummary(accounts)) {
                    session.requestSettings(.accounts)
                }.accessibilityIdentifier("settings.providers")
                Divider()
                PreferenceLink(title: "Choose calendars", symbol: "calendar", value: "\(calendars.filter(\.isSelected).count) of \(calendars.count) shown") {
                    session.requestSettings(.calendarSettings)
                }
                Divider()
                PreferenceLink(title: "Meeting reminders", symbol: "bell", value: reminderSummary) {
                    session.requestSettings(.notifications)
                }.accessibilityIdentifier("attention.reminder-settings")
                Divider()
                PreferenceLink(title: "Meet link rules", symbol: "link", value: rules == 1 ? "1 rule" : "\(rules) rules") {
                    session.requestSettings(.linkRules)
                }
            }
        }
    }

    private var loginEnabled: Binding<Bool> {
        Binding(get: { workspace.loginEnabled }, set: { enabled in Task { await workspace.setLoginEnabled(enabled) } })
    }

    private func accountSummary(_ accounts: [ProviderConnection]) -> String {
        let issues = accounts.filter { $0.health != .ready }.count
        if issues > 0 { return "\(issues) to review" }
        return accounts.isEmpty ? "Connect" : "\(accounts.count) connected"
    }

    private var reminderSummary: String {
        if workspace.paused { return "Paused" }
        if workspace.systemEnabled && !workspace.notificationsAllowed { return "Check permission" }
        guard workspace.systemEnabled || workspace.fullScreen else { return "Off" }
        return workspace.leadMinutes == 0 ? "At start" : "\(workspace.leadMinutes) min before"
    }
}
