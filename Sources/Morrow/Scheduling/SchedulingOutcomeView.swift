import AppKit
import SwiftUI
import MorrowCore

struct SchedulingOutcomeView: View {
    let screen: ScreenID
    let session: ShellSession
    @Bindable var workspace: SchedulingWorkspace
    @State private var copied = false
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if screen == .writeError && workspace.failedToOpenEvent {
                HeadingView(title: "Couldn’t open meeting", subtitle: "No changes were sent to the calendar.")
                Button("Back to meetings") { session.request(.today) }
                    .buttonStyle(MorrowButtonStyle(primary: true))
            } else if screen == .writeError {
                recovery
            } else if let receipt = workspace.receipt {
                HeadingView(title: heading(receipt), subtitle: receipt.calendarName)
                receiptDetails(receipt)
                if screen == .partial { incompleteCall }
                if let link = receipt.link, !receipt.isCanceled {
                    ComposerMeetLink(link: link, session: session, linkID: "schedule.saved-link",
                                     copyID: "schedule.copy-link", openID: "schedule.open-link")
                }
                receiptActions(receipt)
            } else {
                HeadingView(title: "No saved event", subtitle: "You can continue editing your draft.")
                returnButton
            }
        }
    }

    @ViewBuilder private var recovery: some View {
        HeadingView(title: workspace.outcomeUnknown ? "Save unconfirmed" : "Couldn’t save meeting",
                    subtitle: workspace.outcomeUnknown
                      ? "Check the original request before retrying. The calendar may already contain the event."
                      : "Morrow kept the draft. Check the request or edit your details.")
        Button("Check original request") { workspace.checkResult() }
            .buttonStyle(MorrowButtonStyle(primary: true)).disabled(workspace.busy)
            .accessibilityIdentifier("schedule.check-result")
        if workspace.appleOutcomeUnknown {
            NoteView(text: "Check Apple Calendar first. A separate draft could duplicate the original event.", warning: true)
            Toggle("I checked Calendar and understand a separate action may create another event", isOn: $workspace.acknowledgeAppleResult)
            Button("Start a separate draft") { workspace.acknowledgeAppleUnknown() }
                .buttonStyle(MorrowButtonStyle()).disabled(!workspace.acknowledgeAppleResult || workspace.busy)
        }
        if workspace.canRetryCreate && !workspace.outcomeUnknown {
            Button("Retry with the same event ID") { workspace.retryCreate() }
                .buttonStyle(MorrowButtonStyle()).disabled(workspace.busy)
                .accessibilityIdentifier("schedule.retry-create")
        }
        returnButton
        ComposerGroup {
            ComposerAction(title: "Manage connections", symbol: "person.crop.circle", accessory: "chevron.right") {
                session.request(.accounts)
            }
            Divider()
            ComposerAction(title: "Open Calendar for advanced changes", symbol: "calendar", accessory: "arrow.up.right") {
                workspace.openProvider()
            }
        }
    }

    private var returnButton: some View {
        Button("Return to draft") { session.request(workspace.isEditing ? .editing : .schedule) }
            .buttonStyle(MorrowButtonStyle(expands: true)).disabled(workspace.busy)
    }

    private func receiptDetails(_ receipt: SchedulingReceipt) -> some View {
        ComposerGroup {
            DetailPair(label: "Title", value: receipt.title)
            DetailPair(label: "When", value: SchedulingView.spanText(receipt.span))
            DetailPair(label: "Duration", value: SchedulingRange.durationLabel(for: receipt.span))
            DetailPair(label: "Time zone", value: timeZoneID(receipt.span))
            if !receipt.isCanceled {
                DetailPair(label: "Reminder", value: receipt.localReminder?.label ?? (receipt.span.isAllDay ? "None" : "Default"))
                    .accessibilityIdentifier("schedule.saved-reminder")
            }
            DetailPair(label: "Scope", value: receipt.scope)
            Divider()
            DetailPair(label: "Calendar", value: receipt.isCanceled ? "Cancellation confirmed" : "Event saved")
            DetailPair(label: "Call", value: conferenceText(receipt.conferenceStatus))
            DetailPair(label: "Invitations", value: receipt.invitationStatus)
            if screen == .savedDetails {
                Divider()
                HStack(alignment: .top, spacing: 14) {
                    Text("Event ID").foregroundStyle(Palette(scheme).muted).frame(width: 78, alignment: .leading)
                    Text(receipt.eventID).frame(maxWidth: .infinity, alignment: .leading)
                        .textSelection(.enabled).accessibilityIdentifier("schedule.receipt-event-id")
                }.morrowFont(12).padding(.vertical, 7)
                if !receipt.recurrenceSummary.isEmpty { DetailPair(label: "Repeats", value: receipt.recurrenceSummary) }
            }
        }
    }

    @ViewBuilder private var incompleteCall: some View {
        NoteView(text: "Morrow checks or repairs the Meet link on the saved event. It won’t create another event.", warning: true)
        Button("Check Meet link status") { workspace.checkResult() }
            .buttonStyle(MorrowButtonStyle(primary: true)).disabled(workspace.busy)
            .accessibilityIdentifier("schedule.check-conference")
        if workspace.canRepairConference {
            Button("Retry Meet link only") { workspace.repairConference() }
                .buttonStyle(MorrowButtonStyle()).disabled(workspace.busy)
                .accessibilityIdentifier("schedule.repair-conference")
        }
    }

    @ViewBuilder private func receiptActions(_ receipt: SchedulingReceipt) -> some View {
        ComposerGroup {
            ComposerAction(title: copied ? "Details copied" : "Copy event details", symbol: "doc.on.doc",
                           accessory: copied ? "checkmark" : "doc.on.clipboard") {
                copyDetails(receipt)
            }
            .accessibilityIdentifier("schedule.copy-details")
            if screen != .savedDetails {
                Divider()
                ComposerAction(title: "View saved receipt", symbol: "doc.text", accessory: "chevron.right") {
                    session.request(.savedDetails)
                }
                .accessibilityIdentifier("schedule.saved-details")
            }
            if workspace.hasSavedDraft {
                Divider()
                ComposerAction(title: "Resume unsaved changes", symbol: "pencil", accessory: "chevron.right") {
                    workspace.resumeDraft()
                }
                .accessibilityIdentifier("schedule.resume")
            } else if !receipt.isCanceled {
                Divider()
                ComposerAction(title: "Edit this meeting", symbol: "pencil", accessory: "chevron.right") {
                    workspace.reopenSaved()
                }
                .accessibilityIdentifier("schedule.edit-saved")
            }
        }
        ViewThatFits(in: .horizontal) {
            HStack { navigation }
            VStack(alignment: .leading) { navigation }
        }
    }

    @ViewBuilder private var navigation: some View {
        Button("Back to my day") { session.request(.today) }.buttonStyle(MorrowButtonStyle(quiet: true))
        if !workspace.hasSavedDraft {
            Button("Schedule another meeting", systemImage: "plus") { workspace.startNew() }
                .buttonStyle(MorrowButtonStyle(expands: true)).disabled(workspace.busy)
                .accessibilityIdentifier("schedule.another")
        }
    }

    private func heading(_ receipt: SchedulingReceipt) -> String {
        if receipt.isCanceled { return "The meeting is canceled." }
        return screen == .partial ? "Event saved, check Meet link" : "Meeting saved"
    }

    private func timeZoneID(_ span: EventSpan) -> String {
        switch span { case .timed(_, _, let zone), .allDay(_, _, let zone): zone }
    }

    private func copyDetails(_ receipt: SchedulingReceipt) {
        let lines = [receipt.title, receipt.calendarName, SchedulingView.spanText(receipt.span), timeZoneID(receipt.span),
                     receipt.recurrenceSummary, receipt.scope, conferenceText(receipt.conferenceStatus),
                     receipt.invitationStatus, receipt.link?.value]
        NSPasteboard.general.clearContents()
        copied = NSPasteboard.general.setString(lines.compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: "\n"), forType: .string)
    }

    private func conferenceText(_ status: String) -> String {
        switch status {
        case "ready": "Google Meet link ready"
        case "pending": "Google Meet link is still being prepared"
        case "failure": "Google Meet link creation failed. The event is kept."
        default: status
        }
    }
}
