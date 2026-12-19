import SwiftUI

struct DiagnosticsPreferences: View {
    let session: ShellSession
    let workspace: LocalWorkspace
    @State private var didCopy = false
    @State private var expanded = false

    var body: some View {
        HeadingView(title: "Diagnostics", subtitle: "Review sync status and permissions before sharing a support report.")
        PreferenceGroup(title: "Connection health") {
            PreferenceLink(title: "Calendars", symbol: "calendar", value: calendarStatus) {
                session.requestSettings(.calendarSettings)
            }
            Divider()
            PreferenceLink(title: "Google accounts", symbol: "person.crop.circle", value: "Check or reconnect") {
                session.requestSettings(.accounts)
            }
            if let attention = session.attention {
                Divider()
                PreferenceLink(title: "Notifications", symbol: "bell", value: attention.notificationStatusText) {
                    session.requestSettings(.notifications)
                }
            }
        }
        PreferenceGroup(title: "Redacted report") {
            PreferenceCaption(text: "The report excludes account identifiers, event titles, attendees, credentials and meeting links.")
            PreferenceActions {
                Button(didCopy ? "Report copied" : "Copy redacted report", systemImage: didCopy ? "checkmark" : "doc.on.doc", action: copy)
                    .accessibilityIdentifier("diagnostics.copy")
                Button("Refresh local calendars", systemImage: "arrow.clockwise") { workspace.requestRefresh() }
                    .disabled(workspace.isRefreshing)
            }.buttonStyle(MorrowButtonStyle())
            Divider()
            ComposerAction(title: "Preview report", symbol: "doc.text.magnifyingglass",
                           accessory: expanded ? "chevron.up" : "chevron.down") {
                expanded.toggle()
            }
            .accessibilityIdentifier("diagnostics.preview")
            .accessibilityValue(expanded ? "Expanded" : "Collapsed")
            if expanded {
                Text(diagnostics)
                    .morrowFont(11.5, design: .monospaced)
                    .lineSpacing(3)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("diagnostics.report")
            }
        }
        .onChange(of: diagnostics) { didCopy = false }
    }

    private var calendarStatus: String {
        if workspace.isRefreshing || session.google?.syncing == true { return "Refreshing…" }
        if workspace.dataError != nil || workspace.hasStaleSources { return "Check sync" }
        if !workspace.canReadAgenda { return "No connection" }
        let count = workspace.calendars.filter(\.isSelected).count
        return count == 1 ? "1 calendar shown" : "\(count) calendars shown"
    }

    private func copy() {
        NSPasteboard.general.clearContents()
        didCopy = NSPasteboard.general.setString(diagnostics, forType: .string)
    }

    private var diagnostics: String {
        [workspace.redactedDiagnostics, session.attention?.redactedDiagnostics].compactMap { $0 }.joined(separator: "\n\n")
    }
}
