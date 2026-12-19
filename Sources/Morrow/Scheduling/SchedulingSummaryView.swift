import SwiftUI
import MorrowCore

struct SchedulingSummaryView: View {
    let workspace: SchedulingWorkspace

    var body: some View {
        ComposerGroup {
            DetailPair(label: "Title", value: workspace.draft?.title ?? workspace.title)
            DetailPair(label: "Calendar", value: workspace.choices.first { $0.id == workspace.destinationID }?.name ?? "Choose a calendar")
            Divider()
            if let span = workspace.range.span {
                DetailPair(label: "When", value: SchedulingView.spanText(span))
                DetailPair(label: "Duration", value: SchedulingRange.durationLabel(for: span))
            }
            DetailPair(label: "Reminder", value: workspace.form.localReminder?.label ?? (workspace.allDay ? "None" : "Default"))
                .accessibilityIdentifier("schedule.review-reminder")
            DetailPair(label: "Time zone", value: workspace.timeZoneID)
            DetailPair(label: "Repeats", value: SchedulingView.repeatText(workspace))
            if workspace.isEditing { DetailPair(label: "Scope", value: workspace.editScope.label) }
            Divider()
            DetailPair(label: "Call", value: conferenceText)
            DetailPair(label: "Guests", value: guestText)
            if !workspace.location.isEmpty { DetailPair(label: "Location", value: workspace.location) }
            if !workspace.notes.isEmpty { DetailPair(label: "Notes", value: workspace.notes) }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("schedule.summary")
    }

    private var conferenceText: String {
        if let conference = workspace.draft?.conference {
            switch conference {
            case .googleMeet: return "Google Meet · destination calendar account"
            case .none: return "No video call"
            case .existing(let link): return "Existing Google Meet · " + link.value
            }
        }
        if workspace.includeMeet { return "Google Meet · destination calendar account" }
        if !workspace.existingLink.isEmpty { return workspace.existingLink }
        return "No video call"
    }
    private var guestText: String {
        if workspace.requiresInvitationConfirmation && workspace.guestText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return "Remove all guests"
        }
        if let draft = workspace.draft {
            return draft.guests.isEmpty ? "No invitation request" : draft.guests.joined(separator: ", ")
        }
        return workspace.guestText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "No invitation request" : workspace.guestText
    }
}
