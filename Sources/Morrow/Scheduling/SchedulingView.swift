import SwiftUI
import MorrowCore

struct SchedulingView: View {
    let screen: ScreenID
    let session: ShellSession
    @Bindable var workspace: SchedulingWorkspace

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            switch screen {
            case .schedule where workspace.needsDraftChoice:
                HeadingView(title: "Unfinished changes", subtitle: draftName)
                Button("Resume draft", action: workspace.resumeDraft)
                    .buttonStyle(MorrowButtonStyle(primary: true))
                    .accessibilityIdentifier("schedule.resume")
                Button(role: .destructive, action: workspace.replaceDraft) {
                    Text(replaceLabel)
                }
                .buttonStyle(MorrowButtonStyle(expands: true))
                .accessibilityIdentifier("schedule.discard")
                Button("Back to meetings") { session.request(.today) }
                    .buttonStyle(MorrowButtonStyle(quiet: true))
            case .schedule, .editing, .recurrence:
                SchedulingFormView(session: session, workspace: workspace)
            case .timezones:
                SchedulingTimeZonesView(session: session, workspace: workspace)
            case .review:
                SchedulingReviewView(session: session, workspace: workspace)
            case .conflict:
                SchedulingConflictView(session: session, workspace: workspace)
            case .quickAdd:
                SchedulingQuickAddView(session: session, workspace: workspace)
            case .series:
                HeadingView(title: "Edit recurring meeting", subtitle: "Choose the scope before reviewing your changes.")
                ForEach(workspace.supportedScopes, id: \.rawValue) { scope in
                    Button { workspace.selectScope(scope) } label: {
                        HStack {
                            Text(scope.label).multilineTextAlignment(.leading)
                            Spacer()
                            if workspace.editScope == scope { Image(systemName: "checkmark").accessibilityHidden(true) }
                        }
                    }
                    .buttonStyle(MorrowButtonStyle(expands: true))
                    .accessibilityValue(workspace.editScope == scope ? "Selected" : "Not selected")
                    .accessibilityIdentifier("schedule.scope." + scope.rawValue)
                    .disabled(workspace.busy)
                }
                NoteView(text: "You’ll see this selection again before saving.")
                Button("Back to draft", action: backToDraft).buttonStyle(MorrowButtonStyle(quiet: true)).disabled(workspace.busy)
            case .delete:
                HeadingView(title: "Cancel this meeting?", subtitle: "Review the event and scope. This is the final confirmation.")
                if let value = workspace.cancellationDraft {
                    ComposerGroup {
                        DetailPair(label: "Title", value: value.title)
                        DetailPair(label: "When", value: Self.spanText(value.span))
                        DetailPair(label: "Calendar", value: workspace.selected?.name ?? "Selected calendar")
                        Divider()
                        DetailPair(label: "Scope", value: workspace.cancellationScope.label)
                        DetailPair(label: "Guests", value: value.guests.isEmpty ? "Provider-managed invitations, if any" : value.guests.joined(separator: ", "))
                    }
                }
                NoteView(text: "Canceling removes the selected meeting, discards unsaved changes and asks the calendar provider to notify guests where supported.", warning: true)
                Button("Keep meeting", action: backToDraft).buttonStyle(MorrowButtonStyle())
                Button("Confirm cancellation", role: .destructive) { workspace.confirmDelete() }
                    .buttonStyle(MorrowButtonStyle(expands: true))
                    .disabled(!workspace.canWrite || workspace.busy)
                    .accessibilityIdentifier("schedule.confirm-delete")
            case .saved, .savedDetails, .partial, .writeError:
                SchedulingOutcomeView(screen: screen, session: session, workspace: workspace)
            default:
                HeadingView(title: "Your calendar draft")
                Button("Back to draft", action: backToDraft).buttonStyle(MorrowButtonStyle())
            }
            if workspace.busy {
                ProgressView("Working on your request…").controlSize(.small).morrowFont(12)
                    .accessibilityIdentifier("schedule.busy")
            }
            if let message = workspace.message {
                NoteView(text: message, warning: true).accessibilityIdentifier("schedule.message")
            }
        }
        .morrowFont(12)
    }

    private func backToDraft() { workspace.cancelDeletion(); session.request(workspace.isEditing ? .editing : .schedule) }

    private var draftName: String {
        if !workspace.quickText.isEmpty { return workspace.quickText }
        return workspace.title.isEmpty ? "You have an unsaved meeting." : workspace.title
    }

    private var replaceLabel: String {
        switch workspace.draftReplacement {
        case .edit: return "Discard changes and edit the selected meeting"
        case .quickAdd: return "Discard changes and open Quick Add"
        case .meeting(let day):
            if let date = day?.date(in: .current) {
                return "Discard changes and start on \(date.formatted(.dateTime.month().day()))"
            }
            return "Discard changes and start a new meeting"
        case nil: return "Discard changes"
        }
    }

    static func dateText(_ date: Date, zone: String, includeTime: Bool = true) -> String {
        var style = Date.FormatStyle(date: .abbreviated, time: includeTime ? .shortened : .omitted)
        style.timeZone = TimeZone(identifier: zone) ?? .gmt
        return date.formatted(style)
    }

    static func spanText(_ span: EventSpan) -> String {
        switch span {
        case .timed(let start, let end, let zone):
            let timeZone = TimeZone(identifier: zone) ?? .gmt
            if LocalDay(containing: start, in: timeZone) == LocalDay(containing: end, in: timeZone),
               timeZone.secondsFromGMT(for: start) == timeZone.secondsFromGMT(for: end) {
                var style = Date.FormatStyle(date: .omitted, time: .shortened)
                style.timeZone = timeZone
                return dateText(start, zone: zone) + " – " + end.formatted(style)
            }
            return dateText(start, zone: zone) + " to " + dateText(end, zone: zone)
        case .allDay(let first, let end, _):
            let left = first.date(in: .gmt).map { dateText($0, zone: "GMT", includeTime: false) } ?? ""
            let right = end.adding(days: -1)?.date(in: .gmt).map { dateText($0, zone: "GMT", includeTime: false) } ?? ""
            return left == right ? left + " · All day" : left + " to " + right + " · All day"
        }
    }

    static func repeatText(_ workspace: SchedulingWorkspace) -> String {
        guard workspace.repeatFrequency != "none" else { return "Does not repeat" }
        let unit: String
        switch workspace.repeatFrequency {
        case "daily": unit = "day"
        case "weekly": unit = "week"
        case "monthly": unit = "month"
        case "yearly": unit = "year"
        default: return "Repeat rule"
        }
        let frequency = workspace.repeatInterval == 1 ? "Every " + unit : "Every \(workspace.repeatInterval) \(unit)s"
        return frequency + (workspace.repeatByDate
            ? " · through " + dateText(workspace.repeatUntil, zone: workspace.timeZoneID, includeTime: false)
            : workspace.repeatCount == 1 ? " · 1 occurrence" : " · \(workspace.repeatCount) occurrences")
    }
}
