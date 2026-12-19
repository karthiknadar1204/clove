#if DEBUG
import SwiftUI
import MorrowCore

struct FeaturePreview: View {
    let screen: ScreenID
    let session: ShellSession

    var body: some View {
        if !screen.isApproved {
            LicensePreview(screen: screen, session: session)
        } else {
            switch screen {
            case .welcome, .source, .permission, .permissionDenied, .providerPicker, .auth, .calendarPick, .ready, .reminderPermission:
                OnboardingPreview(screen: screen, session: session)
            case .instant, .generating, .created, .creationError, .opening:
                CallPreview(screen: screen, session: session)
            case .event, .readOnly, .noLink, .savedDetails, .linkChoices:
                EventDetailPreview(screen: screen, session: session)
            case .search, .searchEmpty:
                SearchPreview(screen: screen, session: session)
            case .schedule, .editing, .roomEditor, .newReminder, .quickAdd, .allDay:
                ComposerPreview(screen: screen, session: session)
            case .conflict, .timezones, .recurrence, .review, .saved, .series, .delete, .partial, .writeError:
                SchedulingPreview(screen: screen, session: session)
            case .reminder, .fullAlert, .notificationBlocked, .autoOpen, .privateAlert:
                ReminderPreview(screen: screen, session: session)
            case .accounts, .reconnect, .disconnect, .calendarSettings, .routing, .linkRules, .shortcuts, .shortcutConflict,
                 .notifications, .appearance, .general, .privacy, .diagnostics, .update, .reminders, .hiddenEvents:
                SettingsPane(screen: screen, session: session)
            default:
                Text("Open this view from its main tab.")
            }
        }
    }
}
#endif
