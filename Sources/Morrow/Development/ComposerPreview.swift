#if DEBUG
import SwiftUI
import MorrowCore

struct ComposerPreview: View {
    let screen: ScreenID
    @Bindable var session: ShellSession
    @State private var notesExpanded = false

    var body: some View {
        if screen == .roomEditor {
            SavedLinkForm(name: $session.model.roomDraft.name, url: $session.model.roomDraft.url, host: $session.model.roomDraft.hostLabel,
                          editing: false, cancel: { session.request(.rooms) }, save: { session.unavailable("Saving a preview bookmark", phase: 2) })
        } else {
        VStack(alignment: .leading, spacing: 17) {
            HeadingView(title: title, subtitle: screen == .roomEditor ? "Name a room so it is always one click away." : "Keep the details together. Nothing is sent from this preview.")
            if screen == .quickAdd {
                FormField(title: "Quick add", text: $session.model.meetingDraft.quickAdd, identifier: "draft.quick-add")
                NoteView(text: "Try ‘Design review tomorrow at 11 for 45 minutes /Work’. Parsing and date validation arrive with quick-add implementation.")
            } else if screen == .newReminder {
                FormField(title: "Title", text: $session.reminderTitle, identifier: "reminder.title")
                Picker("List", selection: $session.reminderList) { Text("Work").tag("Work"); Text("Personal").tag("Personal") }
                DatePicker("Due", selection: $session.reminderDate)
                NoteView(text: "Reminders needs a separate permission. Calendar access does not imply Reminders access.")
            } else {
                FormField(title: "Title", text: $session.model.meetingDraft.title, identifier: "draft.title")
                Picker("Calendar", selection: $session.model.meetingDraft.calendar) {
                    Text("Work · Sample account").tag("Work · Sample account")
                    Text("Personal · Sample account").tag("Personal · Sample account")
                }
                if screen == .allDay {
                    DatePicker("First day", selection: $session.model.meetingDraft.date, displayedComponents: .date)
                    DatePicker("Last day", selection: $session.model.meetingDraft.end, displayedComponents: .date)
                    FormField(title: "Location", text: $session.model.meetingDraft.location)
                    FormField(title: "Notes", text: $session.model.meetingDraft.notes)
                } else {
                    HStack {
                        DatePicker("Date", selection: $session.model.meetingDraft.date, displayedComponents: .date)
                        Picker("Time zone", selection: $session.model.meetingDraft.timeZone) {
                            ForEach(["Asia/Kolkata", "Europe/London", "America/New_York"], id: \.self) { Text($0) }
                        }
                    }
                    Toggle("All-day event", isOn: $session.model.meetingDraft.allDay)
                    if !session.model.meetingDraft.allDay {
                        HStack {
                            DatePicker("Starts", selection: $session.model.meetingDraft.start, displayedComponents: .hourAndMinute)
                            DatePicker("Ends", selection: $session.model.meetingDraft.end, displayedComponents: .hourAndMinute)
                        }
                    }
                    Picker("Video call", selection: $session.model.meetingDraft.video) {
                        ForEach(["Google Meet · Work account", "Zoom · Studio account", "Teams · Client account", "No video call", "Paste an existing link"], id: \.self) { Text($0) }
                    }
                    FormField(title: "Guests", text: $session.model.meetingDraft.guests)
                    DisclosureGroup("Location and notes", isExpanded: $notesExpanded) {
                        FormField(title: "Location or existing URL", text: $session.model.meetingDraft.location)
                        TextField("What should everyone prepare?", text: $session.model.meetingDraft.notes, axis: .vertical)
                            .lineLimit(3...6).textFieldStyle(.roundedBorder).accessibilityLabel("Notes")
                    }
                    HStack {
                        Button(session.model.meetingDraft.repeatRule) { session.request(.recurrence) }
                        Spacer()
                        Button("Compare time zones") { session.request(.timezones) }
                    }.buttonStyle(MorrowButtonStyle(quiet: true))
                    NoteView(text: "Conflict checks use your selected readable calendars. Guest availability has not been checked.")
                }
                if screen == .allDay {
                    NoteView(text: "All-day dates have a provider-specific exclusive end. They are not the next joinable call.")
                }
            }
            HStack {
                Button("Cancel") { session.request(screen == .roomEditor ? .rooms : .today) }.buttonStyle(MorrowButtonStyle())
                if screen == .schedule || screen == .editing || screen == .allDay {
                    Button("Review draft") { session.request(.review) }.buttonStyle(MorrowButtonStyle(primary: true))
                } else {
                    Button(screen == .quickAdd ? "Open editable preview" : "Save") { session.unavailable("Saving this draft", phase: screen == .roomEditor ? 2 : 8) }.buttonStyle(MorrowButtonStyle(primary: true))
                }
            }
            Text("Drafts stay in memory when this window or the popover closes.").font(.caption).foregroundStyle(.secondary)
        }.padding(.top, 8)
        }
    }
    private var title: String {
        switch screen {
        case .roomEditor: "Your own little shortcut."
        case .editing: "Edit meeting"
        case .newReminder: "A little reminder."
        case .quickAdd: "Say it in one line."
        case .allDay: "A day to keep clear."
        default: "Make time for a meeting"
        }
    }
}
#endif
