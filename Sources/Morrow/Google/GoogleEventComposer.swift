import SwiftUI
import MorrowCore

struct GoogleEventComposer: View {
    @Bindable var google: GoogleWorkspace
    @State private var moreOptions = false

    private func formatted(_ date: Date) -> String {
        var style = Date.FormatStyle(date: .abbreviated, time: .shortened)
        style.timeZone = TimeZone(identifier: google.timeZoneID) ?? .current
        return date.formatted(style)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            if google.selected?.requiresReauthorization == true {
                NoteView(text: "Reconnect the selected account to continue with this Google event.", warning: true)
                Button("Reconnect Google", systemImage: "arrow.clockwise") { google.requestCapability(.editOwnedEvents) }
                    .buttonStyle(MorrowButtonStyle(primary: true))
                    .accessibilityIdentifier("google.reconnect")
            } else if google.accounts.isEmpty {
                NoteView(text: "Connect a Google account from Meetings first.")
            } else if !google.canWrite {
                NoteView(text: GoogleCapability.editOwnedEvents.explanation)
                Button("Enable owned-calendar editing") { google.requestCapability(.editOwnedEvents) }
                    .buttonStyle(MorrowButtonStyle(primary: true)).accessibilityIdentifier("google.enable-events")
            } else if google.reviewing {
                review
            } else {
                form
            }
            Button("Create an instant link instead", systemImage: "video") { google.returnToInstant() }
                .buttonStyle(MorrowButtonStyle(quiet: true))
        }
    }

    @ViewBuilder private var review: some View {
        ComposerGroup {
            DetailPair(label: "Account", value: google.selected?.email ?? "")
            DetailPair(label: "Calendar", value: google.ownedCalendars.first { $0.id == google.calendarID }?.name ?? "")
            Divider()
            DetailPair(label: "Title", value: google.title)
            DetailPair(label: "Starts", value: formatted(google.startDate))
            DetailPair(label: "Ends", value: formatted(google.endDate))
            DetailPair(label: "Time zone", value: google.timeZoneID)
            Divider()
            DetailPair(label: "Guests", value: google.editing != nil ? "Unchanged · no update emails requested" : google.guestText.isEmpty ? "No invitations" : google.guestText)
        }
        Button(google.editing == nil ? "Create event and Meet" : "Save event changes") { google.create() }
            .buttonStyle(MorrowButtonStyle(primary: true)).accessibilityIdentifier("google.confirm-event")
        Button("Back to draft") { google.reviewing = false }.buttonStyle(MorrowButtonStyle())
    }

    @ViewBuilder private var form: some View {
        FormField(title: "Title", text: $google.title, identifier: "google.event-title", placeholder: "Add a meeting title")
        MorrowPicker("Account", selection: $google.selectedConnectionID,
                     options: google.accounts.map { MorrowOption($0.id, $0.email) }, systemImage: "person.crop.circle")
            .disabled(google.editing != nil).accessibilityIdentifier("google.event-account")
            .onChange(of: google.selectedConnectionID) { google.chooseCalendar() }
        MorrowPicker("Owned calendar", selection: $google.calendarID,
                     options: google.ownedCalendars.map { MorrowOption($0.id, $0.name) }, systemImage: "calendar")
            .disabled(google.editing != nil).accessibilityIdentifier("google.event-calendar")
        if google.ownedCalendars.isEmpty {
            NoteView(text: "No calendar you own supports Google Meet. Refresh your Google connection or choose another account.", warning: true)
        }
        VStack(alignment: .leading, spacing: 6) {
            Text("Start").morrowFont(11, weight: .medium).foregroundStyle(.secondary)
            ComposerDateField(title: "Start", selection: $google.startDate, includesTime: true, identifier: "google.event-start")
            Text("End").morrowFont(11, weight: .medium).foregroundStyle(.secondary)
            ComposerDateField(title: "End", selection: $google.endDate, includesTime: true, identifier: "google.event-end")
            Label(google.timeZoneID, systemImage: "globe").morrowFont(11).foregroundStyle(.secondary)
        }
        .environment(\.timeZone, TimeZone(identifier: google.timeZoneID) ?? .current)
        ComposerGroup {
            ComposerAction(title: "Guests and time zone", symbol: "person.2", accessory: moreOptions ? "chevron.up" : "chevron.down") {
                moreOptions.toggle()
            }
            .accessibilityValue(moreOptions ? "Expanded" : "Collapsed")
            if moreOptions {
                VStack(alignment: .leading, spacing: 10) {
                    FormField(title: "Time zone", text: $google.timeZoneID, identifier: "google.event-zone", placeholder: "Europe/London")
                    if google.editing == nil {
                        FormField(title: "Guests", text: $google.guestText, identifier: "google.event-guests",
                                  placeholder: "Email addresses, separated by commas")
                    } else {
                        NoteView(text: "To change the guest list, open Google Calendar.")
                    }
                }.padding(.vertical, 8)
            }
        }
        if !google.guestText.isEmpty {
            Toggle("Send invitation requests to these guests", isOn: $google.invitationsConfirmed)
                .morrowFont(12).accessibilityIdentifier("google.invite-confirm")
        }
        Button("Review event") { google.review() }
            .buttonStyle(MorrowButtonStyle(primary: true)).disabled(google.calendarID.isEmpty)
            .accessibilityIdentifier("google.review-event")
        NoteView(text: "This form skips conflict checks and repeat rules. Each new event includes a Meet link.")
    }
}
