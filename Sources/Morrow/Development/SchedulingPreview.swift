#if DEBUG
import SwiftUI
import MorrowCore

struct SchedulingPreview: View {
    let screen: ScreenID
    @Bindable var session: ShellSession

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            switch screen {
            case .conflict:
                HeadingView(title: "There’s an overlap.", subtitle: "A sample conflict in the proposed meeting time.")
                NoteView(text: "Portfolio review · 11:30–12:15 · Studio calendar", warning: true)
                DetailPair(label: "11:30", value: "Portfolio review · Busy")
                DetailPair(label: "11:45", value: "Your proposed Design review · Overlap")
                DetailPair(label: "12:15", value: "Example free slot until 13:00")
                Button("Review 12:15–12:45 slot") { session.unavailable("Requested-range availability checks", phase: 8) }.buttonStyle(MorrowButtonStyle(primary: true))
                Button("Schedule anyway") { session.request(.review) }.buttonStyle(MorrowButtonStyle())
            case .timezones:
                HeadingView(title: "Find a time that travels well.", subtitle: "Time-zone comparison is not guest availability.")
                DatePicker("Proposed time", selection: $session.model.meetingDraft.start)
                ForEach(["Asia/Kolkata", "Europe/London", "America/New_York"], id: \.self) { zone in
                    DetailPair(label: zone.components(separatedBy: "/").last?.replacingOccurrences(of: "_", with: " ") ?? zone, value: time(in: zone))
                }
                NoteView(text: "Offsets follow the selected date. Guest free/busy has not been checked.")
            case .recurrence:
                HeadingView(title: "Make this a regular thing.")
                Picker("Repeats", selection: $session.model.meetingDraft.repeatRule) {
                    ForEach(["Does not repeat", "Every week", "Every two weeks", "Every month"], id: \.self) { Text($0) }
                }
                DatePicker("Last date", selection: $session.model.meetingDraft.recurrenceEnd, displayedComponents: .date)
                NoteView(text: "Sample weekly preview · Nov 18, Nov 25, Dec 2, Dec 9, Dec 16. Provider-specific recurrence validation is not implemented yet.")
                Button("Use this rule") { session.request(.schedule) }.buttonStyle(MorrowButtonStyle(primary: true))
            case .series:
                HeadingView(title: "Which meetings should change?")
                Picker("Edit scope", selection: $session.model.meetingDraft.recurrenceScope) {
                    ForEach(["This meeting only", "This and following meetings", "All meetings in the series"], id: \.self) { Text($0) }
                }.pickerStyle(.radioGroup)
                NoteView(text: "Only scopes supported by the real writable source will be offered when editing is implemented.")
                Button("Review selected scope") { session.request(.review) }.buttonStyle(MorrowButtonStyle(primary: true))
            case .delete:
                HeadingView(title: "Cancel Design sync?", subtitle: "This is an example organizer confirmation.")
                NoteView(text: "Only a writable event exposes cancellation. Existing invitations must be handled by its source.", warning: true)
                Button("Keep meeting") { session.request(.event) }.buttonStyle(MorrowButtonStyle())
                Button("Cancel meeting", role: .destructive) { session.unavailable("Canceling a calendar event", phase: 8) }.buttonStyle(MorrowButtonStyle())
            case .partial, .writeError:
                HeadingView(title: screen == .partial ? "Your event is here. The call link needs attention." : "Your draft is still here.")
                NoteView(text: screen == .partial ? "Sample partial result: preserve the existing event ID and retry only the failed conference operation." : "The connection ended before the result could be confirmed. Check the original operation before creating again.", warning: true)
                Button(screen == .partial ? "Retry call link only" : "Check request status") { session.unavailable("Reconciling an existing calendar operation", phase: 8) }.buttonStyle(MorrowButtonStyle(primary: true))
                Button("Return to draft") { session.request(.schedule) }.buttonStyle(MorrowButtonStyle())
            default:
                HeadingView(title: screen == .saved ? "A little space, set aside." : "Ready to send?", subtitle: screen == .saved ? "Example saved state. No event was created." : "Review the draft before any invitation is requested.")
                DetailPair(label: "Title", value: session.model.meetingDraft.title)
                DetailPair(label: "Calendar", value: session.model.meetingDraft.calendar)
                DetailPair(label: "When", value: session.model.meetingDraft.date.formatted(date: .abbreviated, time: .omitted))
                DetailPair(label: "Time zone", value: session.model.meetingDraft.timeZone)
                DetailPair(label: "Repeats", value: session.model.meetingDraft.repeatRule)
                DetailPair(label: "Edit scope", value: session.model.meetingDraft.recurrenceScope)
                DetailPair(label: "Guests", value: session.model.meetingDraft.guests)
                NoteView(text: "Event creation, conference readiness, and invitation delivery are separate results. This preview sends nothing.")
                Button(screen == .saved ? "View sample receipt" : "Save and request invitations") {
                    if screen == .saved { session.request(.savedDetails) }
                    else { session.unavailable("Saving and requesting invitations", phase: 8) }
                }.buttonStyle(MorrowButtonStyle(primary: true))
            }
            Button("Back to draft") { session.request(.schedule) }.buttonStyle(MorrowButtonStyle(quiet: true))
        }.padding(.top, 8)
    }

    private func time(in zone: String) -> String {
        let formatter = DateFormatter()
        formatter.timeZone = TimeZone(identifier: zone)
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter.string(from: session.model.meetingDraft.start)
    }
}
#endif
