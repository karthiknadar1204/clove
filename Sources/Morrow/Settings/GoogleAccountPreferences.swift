import SwiftUI
import MorrowCore

struct GoogleAccountPreferences: View {
    let connection: ProviderConnection
    let workspace: ProviderWorkspace
    let session: ShellSession
    let origin: ProviderWorkspace.AuthorizationOrigin
    @State private var expanded = false
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let palette = Palette(scheme)
        PreferenceGroup(title: "") {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "person.crop.circle")
                    .morrowFont(24)
                    .foregroundStyle(palette.accent)
                    .padding(7)
                    .background(palette.tint, in: .circle)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text(connection.email)
                        .morrowFont(13.5, weight: .semibold)
                        .textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(status).morrowFont(11.5, weight: .medium)
                        .foregroundStyle(connection.health == .ready ? palette.provider(.google) : palette.warning)
                        .accessibilityIdentifier("provider.health." + connection.email)
                    if let checked = connection.lastChecked {
                        PreferenceCaption(text: "Last checked " + checked.formatted(date: .abbreviated, time: .shortened))
                    }
                }
            }
            if connection.isActive {
                if connection.health == .ready {
                    permissionActions
                }
                Divider()
                Button {
                    expanded.toggle()
                } label: {
                    HStack(spacing: 7) {
                        Image(systemName: "calendar").foregroundStyle(palette.accent)
                        Text("Selected calendars").morrowFont(12, weight: .medium)
                        Spacer()
                        Text("\(connection.selectedCalendarIDs.count) of \(connection.calendars.count)").morrowFont(12)
                        Image(systemName: expanded ? "chevron.down" : "chevron.right")
                            .morrowFont(10, weight: .semibold).foregroundStyle(palette.muted)
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Selected calendars for " + connection.email)
                .accessibilityIdentifier("provider.calendars-toggle." + connection.email)
                .accessibilityValue(expanded ? "Expanded" : "Collapsed")
                if expanded {
                    ForEach(connection.calendars) { calendar in
                        Toggle(calendar.name, isOn: selection(for: calendar.id))
                            .toggleStyle(.checkbox).morrowFont(12)
                            .accessibilityIdentifier("provider.calendar." + connection.email + "." + calendar.id)
                    }
                }
            }
            Divider()
            PreferenceActions {
                if connection.isActive {
                    Button("Check") { workspace.check(connection.id) }
                        .accessibilityIdentifier("provider.check." + connection.email)
                }
                Button("Reconnect") { session.requestGoogleAccess(.readCalendar, for: connection, from: origin) }
                    .accessibilityIdentifier("provider.reconnect." + connection.email)
                if connection.isActive {
                    Button("Disconnect") {
                        workspace.selectedID = connection.id
                        session.request(.disconnect)
                    }.accessibilityIdentifier("provider.disconnect." + connection.email)
                }
            }
            .buttonStyle(MorrowButtonStyle())
        }
    }

    @ViewBuilder private var permissionActions: some View {
        let canEdit = connection.scopes.contains(GoogleScopes.ownedEvents)
        let canCreate = connection.scopes.contains(GoogleScopes.meetCreation)
        if !canEdit || !canCreate {
            PreferenceActions {
                if !canEdit {
                    Button("Enable calendar editing", systemImage: "calendar.badge.plus") {
                        session.requestGoogleAccess(.editOwnedEvents, for: connection, from: origin)
                    }
                    .accessibilityLabel("Enable calendar editing for " + connection.email)
                    .accessibilityIdentifier("provider.enable-edit." + connection.email)
                }
                if !canCreate {
                    Button("Enable Meet", systemImage: "video") {
                        session.requestGoogleAccess(.createMeet, for: connection, from: origin)
                    }
                    .accessibilityLabel("Enable Meet creation for " + connection.email)
                    .accessibilityIdentifier("provider.enable-meet." + connection.email)
                }
            }
            .buttonStyle(MorrowButtonStyle(quiet: true))
        }
    }

    private func selection(for id: String) -> Binding<Bool> {
        Binding(get: { connection.selectedCalendarIDs.contains(id) },
                set: { workspace.select(id, connectionID: connection.id, selected: $0) })
    }

    private var status: String {
        switch connection.health {
        case .ready:
            let canCreate = connection.scopes.contains(GoogleScopes.meetCreation)
            let canEdit = connection.scopes.contains(GoogleScopes.ownedEvents)
            if !canCreate && !canEdit { return "Connected · read-only Calendar" }
            return "Connected · Calendar" + (canCreate ? " · Meet" : "") + (canEdit ? " · Owned events" : "")
        case .reconnect: return "Reconnect required"
        case .missingPermission: return "Calendar permission missing"
        case .temporarilyUnavailable: return "Temporarily unavailable · information kept"
        case .keychainUnavailable: return "Unlock Keychain and retry"
        case .disconnected: return "Disconnected · information kept"
        }
    }
}
