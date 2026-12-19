import SwiftUI
import MorrowCore

struct LocalScreenContent: View {
    let screen: ScreenID
    let session: ShellSession
    let workspace: LocalWorkspace
    var body: some View {
        switch screen {
        case .schedule, .editing, .conflict, .timezones, .recurrence, .review, .saved, .savedDetails, .series, .delete, .partial, .quickAdd, .writeError:
            if let scheduling = session.scheduling { SchedulingView(screen: screen, session: session, workspace: scheduling).onChange(of: scheduling.form) { scheduling.inputsChanged() } }
        case .reminders, .newReminder, .reminderPermission:
            if let reminders = session.reminders { AppleRemindersView(screen: screen, session: session, workspace: reminders) }
        case .reminder, .fullAlert, .active, .notificationBlocked, .autoOpen, .notifications, .privateAlert:
            if let attention = session.attention { AttentionView(screen: screen, session: session, workspace: attention) }
        case .instant, .generating, .created, .creationError:
            if let google = session.google { GoogleCreationView(screen: screen, session: session, google: google) }
        case .purchase, .checkoutPending, .checkoutCanceled, .checkoutFailed, .licenseEntry, .licenseActivating, .licenseInvalid, .licenseActive, .restoreLicense, .deviceLimit, .licenseDeactivate, .offlineLicense, .licenseRecheckRequired, .licenseRevoked, .licenseSettings:
            if let license = session.license { LicenseFlowView(screen: screen, session: session, license: license) }
        case .today, .empty, .offline:
            LocalAgendaView(session: session, workspace: workspace)
        case .month, .tomorrow:
            LocalCalendarView(session: session, workspace: workspace)
        case .rooms:
            LocalRoomsView(session: session, workspace: workspace)
        case .welcome, .source, .permission, .permissionDenied, .calendarPick, .ready:
            LocalOnboardingView(screen: screen, session: session, workspace: workspace)
        case .roomEditor:
            LocalRoomEditor(session: session, workspace: workspace)
        case .event, .readOnly, .noLink, .allDay:
            LocalEventDetails(origin: session.eventOrigin, session: session, workspace: workspace)
        case .search, .searchEmpty:
            LocalSearchView(session: session, workspace: workspace)
        case .opening, .linkChoices:
            if let meetings = session.meetings { MeetingFlowView(screen: screen, session: session, meetings: meetings) }
        case .shortcutConflict:
            if let shortcuts = session.shortcuts { ShortcutSettingsView(session: session, shortcuts: shortcuts, conflict: true) }
        case .providerPicker, .auth, .accounts, .reconnect, .disconnect:
            if let providers = session.providers { ProviderConnectionView(screen: screen, session: session, workspace: providers, inSettings: false) }
        case .calendarSettings, .appearance, .general, .privacy, .diagnostics, .hiddenEvents:
            LocalSettingsView(screen: screen, session: session, workspace: workspace)
        default:
            VStack(alignment: .leading, spacing: 16) {
                HeadingView(title: "A little more is on the way.", subtitle: "This feature belongs to Phase \(String(format: "%02d", screen.ownerPhase)). No provider request, payment, or remote calendar change has occurred.")
                Button("Back to meetings") { session.request(.today) }.buttonStyle(MorrowButtonStyle())
            }
        }
    }
}
