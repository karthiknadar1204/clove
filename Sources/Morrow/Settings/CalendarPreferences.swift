import SwiftUI
import MorrowCore

struct CalendarPreferences: View {
    let session: ShellSession
    let workspace: LocalWorkspace

    var body: some View {
        let calendars = workspace.calendars
        HeadingView(title: "Calendars", subtitle: "Choose calendars for your agenda, search, menu bar and reminders.")
        PreferenceActions {
            Button("Hidden events", systemImage: "eye.slash") { session.request(.hiddenEvents) }
            Button("Refresh", systemImage: "arrow.clockwise", action: refresh)
                .disabled(workspace.isRefreshing)
            if workspace.isRefreshing { ProgressView().controlSize(.small) }
        }.buttonStyle(MorrowButtonStyle())
        if !workspace.permission.canRead {
            Button("Connect Apple Calendar", systemImage: "plus") { session.request(.permission) }
                .buttonStyle(MorrowButtonStyle())
        }
        if calendars.isEmpty && !workspace.isRefreshing {
            PreferenceGroup(title: "") {
                PreferenceCaption(text: "No calendars available. Connect Google or refresh after adding an account in Apple Calendar.")
                Button("Manage accounts") { session.requestSettings(.accounts) }.buttonStyle(MorrowButtonStyle())
            }
        }
        calendarGroup(title: "Apple Calendar", calendars: calendars.filter { !isGoogle($0) })
        calendarGroup(title: "Google Calendar", calendars: calendars.filter(isGoogle))
        if session.google != nil {
            PreferenceGroup(title: "Calendar copies") {
                GoogleAssociationView(local: workspace)
            }
        }
    }

    private func isGoogle(_ calendar: SourceCalendar) -> Bool {
        GoogleCalendarIdentity.connectionID(sourceID: calendar.sourceID) != nil
    }

    @ViewBuilder private func calendarGroup(title: String, calendars: [SourceCalendar]) -> some View {
        if let first = calendars.first {
            PreferenceGroup(title: "\(title) · \(calendars.filter(\.isSelected).count) of \(calendars.count) shown") {
                ForEach(calendars, id: \.key) { calendar in
                    if calendar.key != first.key { Divider() }
                    LocalCalendarToggle(calendar: calendar, workspace: workspace)
                }
            }
        }
    }

    private func refresh() {
        workspace.requestRefresh()
        workspace.onGoogleRefresh?()
    }
}
