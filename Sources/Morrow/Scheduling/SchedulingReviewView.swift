import SwiftUI
import MorrowCore

struct SchedulingReviewView: View {
    let session: ShellSession
    @Bindable var workspace: SchedulingWorkspace
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HeadingView(title: workspace.isEditing ? "Review changes" : "Review meeting")
            SchedulingSummaryView(workspace: workspace)
            if workspace.conflictOverride {
                NoteView(text: "You continued with an overlap or an incomplete calendar check. Guest availability is unknown.", warning: true)
            }
            Text(invitationNotice)
                .morrowFont(12).foregroundStyle(Palette(scheme).muted)
                .fixedSize(horizontal: false, vertical: true)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { actions }
                VStack(spacing: 8) { actions }
            }
        }
    }

    @ViewBuilder private var actions: some View {
        Button("Edit draft") { session.request(workspace.isEditing ? .editing : .schedule) }
            .buttonStyle(MorrowButtonStyle())
            .disabled(workspace.busy)
            .accessibilityIdentifier("schedule.edit-draft")
        Button(workspace.isEditing ? "Save changes" : "Create event") { workspace.save() }
            .buttonStyle(MorrowButtonStyle(primary: true))
            .disabled(!workspace.canWrite || workspace.busy || workspace.draft == nil)
            .accessibilityIdentifier("schedule.save")
    }

    private var invitationNotice: String {
        if !workspace.guestText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return "Saving asks Google to send invitations or updates. Google may accept the request before it delivers email."
        }
        if workspace.requiresInvitationConfirmation {
            return "Saving removes all guests and requests cancellation emails from Google. Delivery is unconfirmed."
        }
        if workspace.canMeet && workspace.includeMeet {
            return "Google saves the event and creates the Meet link separately."
        }
        return "Saving updates the selected calendar."
    }
}
