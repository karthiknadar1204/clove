import SwiftUI
import MorrowCore

struct LocalOnboardingView: View {
    let screen: ScreenID
    @Bindable var session: ShellSession
    let workspace: LocalWorkspace
    @State private var awaitingPermission = false
    @Environment(\.colorScheme) private var scheme

    private var palette: Palette { Palette(scheme) }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            switch screen {
            case .welcome, .source:
                sources
            case .permission where workspace.permission == .notDetermined:
                HeadingView(title: "Apple Calendar", subtitle: "Morrow needs Full Access to show your agenda and save changes you confirm.")
                NoteView(text: awaitingPermission
                    ? "macOS hasn’t confirmed access yet. Check again or reopen Morrow."
                    : "All readable calendars start selected. Morrow saves event copies on this Mac. You can change the selection after granting access.")
                Button(awaitingPermission ? "Check access" : "Continue", action: requestAccess)
                    .disabled(workspace.isRequestingPermission)
                    .buttonStyle(MorrowButtonStyle(primary: true))
                    .accessibilityIdentifier("calendar.request-access")
            case .permission where workspace.permission.canRead:
                calendarSelection
            case .permission, .permissionDenied:
                ComposerHeading(title: "Calendar access is off", backLabel: "Choose a calendar source") { session.request(.source) }
                Text("In System Settings, open Privacy & Security → Calendars and allow Full Access for Morrow.")
                    .morrowFont(13).fixedSize(horizontal: false, vertical: true)
                Button("Open Calendar privacy settings", systemImage: "arrow.up.right", action: workspace.showPrivacySettings)
                    .buttonStyle(MorrowButtonStyle(primary: true))
                Button("Check access", systemImage: "arrow.clockwise", action: requestAccess)
                    .disabled(workspace.isRequestingPermission)
                    .buttonStyle(MorrowButtonStyle(expands: true))
            case .calendarPick:
                calendarSelection
            default:
                HeadingView(title: "Your agenda is ready", subtitle: "You can change calendars and set meeting reminders in Settings.")
                Button("Open my agenda") { finish(.today) }.buttonStyle(MorrowButtonStyle(primary: true))
            }
            if let error = workspace.actionError { NoteView(text: error, warning: true) }
            if !session.presentsPermissionRequest(screen) {
                Button("Continue with saved links") { finish(.rooms) }
                    .buttonStyle(MorrowButtonStyle(quiet: true, expands: true))
            }
        }
    }

    private var sources: some View {
        VStack(alignment: .leading, spacing: 12) {
            ComposerHeading(title: "Connect a calendar", backLabel: "Back to meetings") { session.request(.today) }
            VStack(alignment: .leading, spacing: 10) {
                sourceButton("Use Apple Calendar", detail: "Use accounts already set up on this Mac.",
                             symbol: "calendar", target: .permission)
                Divider().overlay(palette.line)
                sourceButton("Google Calendar", detail: "Sign in to choose your Google calendars.",
                             symbol: "person.crop.circle", target: .providerPicker)
                    .accessibilityIdentifier("provider.start")
            }
            .padding(12)
            .background(palette.elevated, in: .rect(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(palette.line))
            Text("Google asks separately for calendar access, event changes and Meet link creation.")
                .morrowFont(12).foregroundStyle(palette.muted).fixedSize(horizontal: false, vertical: true)
        }
    }

    private func sourceButton(_ title: String, detail: String, symbol: String, target: ScreenID) -> some View {
        Button { session.request(target) } label: {
            HStack(spacing: 10) {
                Image(systemName: symbol).morrowFont(16).foregroundStyle(palette.accent)
                    .frame(width: 34, height: 34).background(palette.tint, in: .rect(cornerRadius: 10))
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).morrowFont(13, weight: .semibold)
                    Text(detail).morrowFont(11.5).foregroundStyle(palette.muted)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
                Image(systemName: "chevron.right").morrowFont(11).foregroundStyle(palette.muted)
            }
            .multilineTextAlignment(.leading).contentShape(.rect)
        }
        .buttonStyle(.plain).accessibilityLabel(title).accessibilityHint(detail)
    }

    private var calendarSelection: some View {
        let calendars = workspace.calendars
        return VStack(alignment: .leading, spacing: 12) {
            HeadingView(title: "Choose calendars", subtitle: "Selected calendars appear in your agenda and search results.")
            if workspace.isRefreshing { ProgressView("Reading calendars…").controlSize(.small) }
            if !calendars.isEmpty {
                VStack(spacing: 10) {
                    ForEach(calendars, id: \.key) { calendar in
                        if calendar.key != calendars.first?.key { Divider().overlay(palette.line) }
                        LocalCalendarToggle(calendar: calendar, workspace: workspace)
                    }
                }
                .padding(12)
                .background(palette.elevated, in: .rect(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(palette.line))
            } else if !workspace.isRefreshing {
                NoteView(text: "No calendars found. Add an account in Apple Calendar and refresh.")
            }
            Button("Refresh calendars", systemImage: "arrow.clockwise", action: workspace.requestRefresh)
                .buttonStyle(MorrowButtonStyle(quiet: true, expands: true)).disabled(workspace.isRefreshing)
            Button("Continue") { session.request(.ready) }.buttonStyle(MorrowButtonStyle(primary: true))
        }
    }

    private func requestAccess() {
        workspace.requestAccess {
            awaitingPermission = workspace.permission == .notDetermined
            if !awaitingPermission { session.request(workspace.permission.canRead ? .calendarPick : .permissionDenied) }
        }
    }

    private func finish(_ screen: ScreenID) {
        session.hasCompletedOnboarding = true
        session.request(screen)
    }
}
