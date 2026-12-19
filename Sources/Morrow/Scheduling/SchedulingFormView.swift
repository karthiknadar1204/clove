import SwiftUI
import MorrowCore

struct SchedulingFormView: View {
    let session: ShellSession
    @Bindable var workspace: SchedulingWorkspace
    @State private var moreOptions = false
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            ComposerHeading(title: workspace.isEditing ? "Edit meeting" : "New meeting", backLabel: "Back to meetings") {
                session.request(.today)
            }
            if workspace.choices.isEmpty {
                if !accountsNeedingEditing.isEmpty {
                    PreferenceCaption(text: "Choose the Google account you want to schedule with. You’ll review access before continuing.")
                    editingAccess
                } else if let disconnectedAccount {
                    reconnect(disconnectedAccount)
                } else {
                    NoteView(text: "Connect a calendar with editing access to schedule meetings.")
                }
                Button("Manage connections") { session.request(.accounts) }.buttonStyle(MorrowButtonStyle(primary: true))
            } else {
                fields
                    .environment(\.timeZone, timeZone)
                    .disabled(workspace.busy)
            }
        }
    }

    private var fields: some View {
        VStack(alignment: .leading, spacing: 8) {
            FormField(title: "Title", text: $workspace.title, identifier: "schedule.title", placeholder: "Add a meeting title")
            MorrowPicker("Calendar", selection: $workspace.destinationID,
                         options: workspace.choices.map { MorrowOption($0.id, $0.name) }, systemImage: "calendar")
                .disabled(workspace.isEditing)
                .accessibilityIdentifier("schedule.calendar")
                .onChange(of: workspace.destinationID) { workspace.chooseDestination() }
            if !accountsNeedingEditing.isEmpty {
                DisclosureGroup("Enable Google Calendar editing") {
                    editingAccess.padding(.top, 4)
                }
                .morrowFont(11.5, weight: .medium)
                .accessibilityIdentifier("schedule.editing-access")
            }
            SchedulingDateFields(workspace: workspace)
            if workspace.allDayZoneID != nil {
                Label("Time zone · " + workspace.timeZoneID.replacingOccurrences(of: "_", with: " "), systemImage: "globe")
                    .morrowFont(11, weight: .medium).foregroundStyle(Palette(scheme).muted)
                    .accessibilityIdentifier("schedule.calendar-zone")
            } else {
                MorrowPicker("Time zone", selection: $workspace.timeZoneID,
                             options: zoneOptions, systemImage: "globe")
                    .accessibilityIdentifier("schedule.time-zone")
            }
            SchedulingReminderFields(session: session, workspace: workspace)
            options
            validation
            if let disconnectedAccount {
                reconnect(disconnectedAccount)
            } else {
                actions
            }
        }
    }

    private var options: some View {
        ComposerGroup {
            if workspace.canMeet {
                Toggle(isOn: $workspace.includeMeet) {
                    Label("Create a Google Meet link", systemImage: "video")
                        .morrowFont(12, weight: .medium)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .toggleStyle(.switch)
                .controlSize(.small)
                .help("The selected calendar’s Google account hosts the call.")
                .accessibilityIdentifier("schedule.meet")
                .padding(.vertical, 7)
                Divider()
            }
            ComposerAction(title: "More options", symbol: "slider.horizontal.3",
                           accessory: moreOptions ? "chevron.up" : "chevron.down") {
                moreOptions.toggle()
            }
            .accessibilityValue(moreOptions ? "Expanded" : "Collapsed")
            .accessibilityIdentifier("schedule.more-options")
            if moreOptions { additionalFields.padding(.vertical, 8) }
            Divider()
            SchedulingRecurrenceView(workspace: workspace)
            if !workspace.allDay {
                Divider()
                ComposerAction(title: "Compare time zones", symbol: "clock", accessory: "chevron.right") {
                    session.request(.timezones)
                }
                .accessibilityIdentifier("schedule.compare-zones")
            }
        }
    }

    private var additionalFields: some View {
        VStack(alignment: .leading, spacing: 10) {
            FormField(title: "Location", text: $workspace.location, identifier: "schedule.location", placeholder: "Add a location")
            VStack(alignment: .leading, spacing: 4) {
                fieldLabel("Notes")
                TextField("Notes", text: $workspace.notes, prompt: Text("Add a description"), axis: .vertical)
                    .lineLimit(2...6)
                    .textFieldStyle(.plain)
                    .morrowField()
                    .accessibilityLabel("Notes")
                    .accessibilityIdentifier("schedule.notes")
            }
            if !workspace.includeMeet {
                FormField(title: "Existing Google Meet link (optional)", text: $workspace.existingLink,
                          identifier: "schedule.existing-link", placeholder: "https://meet.google.com/…")
            }
            if workspace.canInvite {
                FormField(title: "Guests", text: $workspace.guestText, identifier: "schedule.guests",
                          placeholder: "Email addresses, separated by commas")
                if workspace.requiresInvitationConfirmation {
                    Toggle(workspace.invitationConfirmationLabel, isOn: $workspace.invitationsConfirmed)
                        .accessibilityIdentifier("schedule.invite-confirm")
                }
            } else {
                NoteView(text: "This connection can’t send invitations. Manage guests in the calendar app.")
            }
        }
    }

    @ViewBuilder private var validation: some View {
        if !workspace.canChangeRecurrence {
            NoteView(text: "This edit keeps the existing repeat rule. Open the calendar app to change the series.")
        }
        if !workspace.canWrite {
            NoteView(text: "Morrow can’t write to this calendar. Check its permissions in Accounts.", warning: true)
            Button("Manage connections") { session.request(.accounts) }.buttonStyle(MorrowButtonStyle())
        }
    }

    private var accountsNeedingEditing: [ProviderConnection] {
        session.providers?.connections.filter { account in
            account.isActive && !account.scopes.contains(GoogleScopes.ownedEvents)
                && account.calendars.contains(where: { $0.accessRole == "owner" })
                && (!workspace.isEditing || workspace.destinationID.hasPrefix("google/" + account.id + "/"))
        } ?? []
    }

    private var editingAccess: some View {
        ComposerGroup {
            ForEach(accountsNeedingEditing) { account in
                ComposerAction(title: account.email, symbol: "calendar.badge.plus", accessory: "chevron.right") {
                    session.requestGoogleAccess(.editOwnedEvents, for: account, from: .schedule)
                }
                .accessibilityLabel("Enable calendar editing for " + account.email)
                .accessibilityIdentifier("schedule.enable-edit." + account.email)
            }
        }
        .disabled(session.providers?.isAuthorizing == true)
    }

    private var disconnectedAccount: ProviderConnection? {
        session.providers?.connections.first { account in
            workspace.destinationID.hasPrefix("google/" + account.id + "/")
                && (account.health == .reconnect || account.health == .disconnected)
        }
    }

    private func reconnect(_ account: ProviderConnection) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Reconnect to continue this draft. Nothing will be sent.", systemImage: "arrow.clockwise")
                .morrowFont(11).foregroundStyle(Palette(scheme).muted)
                .fixedSize(horizontal: false, vertical: true)
            Button("Reconnect Google", systemImage: "arrow.clockwise") {
                session.requestGoogleAccess(.editOwnedEvents, for: account, from: .schedule)
            }
            .disabled(session.providers?.isAuthorizing == true)
            .buttonStyle(MorrowButtonStyle(primary: true))
            .accessibilityIdentifier("schedule.reconnect")
        }
    }

    private var actions: some View {
        VStack(alignment: .leading, spacing: 6) {
            Button(workspace.isEditing ? "Review changes" : "Check calendars and review") { workspace.review() }
                .buttonStyle(MorrowButtonStyle(primary: true))
                .disabled(workspace.range.span == nil || workspace.form.reminderIssue != nil)
                .accessibilityIdentifier("schedule.review")
            Text("Morrow checks selected calendars only. Guests may still be busy.")
                .morrowFont(11).foregroundStyle(Palette(scheme).muted)
                .fixedSize(horizontal: false, vertical: true)
            if workspace.isEditing {
                Button("Cancel this meeting…", role: .destructive) { workspace.prepareDelete() }
                    .buttonStyle(MorrowButtonStyle(quiet: true))
                    .accessibilityIdentifier("schedule.delete")
            }
        }
        .disabled(!workspace.canWrite || workspace.busy)
    }

    private func fieldLabel(_ title: String) -> some View {
        Text(title).morrowFont(11, weight: .medium).foregroundStyle(Palette(scheme).muted)
    }

    private var timeZone: TimeZone { TimeZone(identifier: workspace.timeZoneID) ?? .current }

    private static let zoneIDs = Set(TimeZone.knownTimeZoneIdentifiers)
    private static let knownZones = zoneIDs.sorted().map { zone in
        MorrowOption(zone, zone.replacingOccurrences(of: "_", with: " "))
    }

    private var zoneOptions: [MorrowOption<String>] {
        let zone = workspace.timeZoneID
        guard !Self.zoneIDs.contains(zone), TimeZone(identifier: zone) != nil else { return Self.knownZones }
        return [MorrowOption(zone, zone.replacingOccurrences(of: "_", with: " "))] + Self.knownZones
    }
}
