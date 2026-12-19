import SwiftUI
import MorrowCore

struct SchedulingConflictView: View {
    let session: ShellSession
    @Bindable var workspace: SchedulingWorkspace
    @Environment(\.colorScheme) private var scheme
    @State private var showingAll = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HeadingView(title: heading)
            if let draft = workspace.draft {
                Label(SchedulingView.spanText(draft.span), systemImage: "calendar")
                    .morrowFont(13, weight: .medium).foregroundStyle(Palette(scheme).accent)
                if draft.recurrence != nil && workspace.canChangeRecurrence {
                    Label(SchedulingView.repeatText(workspace), systemImage: "repeat")
                        .morrowFont(12).foregroundStyle(Palette(scheme).muted)
                }
            }
            if let report = workspace.conflicts {
                if let count = report.truncatedAfter {
                    NoteView(text: "Only the first \(count) occurrences are included in this check. Later dates may have conflicts.", warning: true)
                        .accessibilityIdentifier("schedule.partial-series-check")
                }
                if !report.missing.isEmpty {
                    NoteView(text: report.missing.count == 1
                        ? "Morrow couldn’t verify one calendar. This time may be busy."
                        : "Morrow couldn’t verify \(report.missing.count) calendars. This time may be busy.", warning: true)
                }
                if !report.overlaps.isEmpty {
                    Text("Observed overlaps").morrowFont(12, weight: .semibold).accessibilityAddTraits(.isHeader)
                    ComposerGroup {
                        ForEach(report.overlaps.prefix(showingAll ? report.overlaps.count : 4)) { event in
                            if event.id != report.overlaps.first?.id { Divider() }
                            overlap(event)
                        }
                        if report.overlaps.count > 4 {
                            Divider()
                            ComposerAction(title: showingAll ? "Show fewer" : "Show all \(report.overlaps.count) overlaps",
                                           symbol: "list.bullet", accessory: showingAll ? "chevron.up" : "chevron.down") {
                                showingAll.toggle()
                            }
                        }
                    }
                } else if report.isComplete {
                    NoteView(text: "No overlap in the selected calendars. Guest availability remains unknown.")
                }
                if !report.alternatives.isEmpty {
                    Text(workspace.repeatFrequency != "none" && workspace.canChangeRecurrence
                         ? "Other times for the whole series" : "Other times in selected calendars")
                        .morrowFont(12, weight: .semibold).accessibilityAddTraits(.isHeader)
                    ComposerGroup {
                        ForEach(report.alternatives, id: \.self) { date in
                            if date != report.alternatives.first { Divider() }
                            ComposerAction(title: "Review " + SchedulingView.dateText(date, zone: workspace.timeZoneID),
                                           symbol: "clock", accessory: "chevron.right") {
                                workspace.chooseAlternative(date)
                            }
                            .disabled(workspace.busy)
                        }
                    }
                }
                Button(report.isComplete && report.overlaps.isEmpty ? "Continue to review" : "Schedule anyway") { workspace.acceptConflicts() }
                    .buttonStyle(MorrowButtonStyle(primary: true))
                    .disabled(workspace.busy || !workspace.canWrite)
                    .accessibilityIdentifier("schedule.override-conflicts")
            } else {
                NoteView(text: "Morrow hasn’t checked this time yet.", warning: true)
            }
            ViewThatFits(in: .horizontal) {
                HStack { actions }
                VStack(alignment: .leading) { actions }
            }
        }
    }

    @ViewBuilder private var actions: some View {
        Button("Check calendars again", systemImage: "arrow.clockwise") { workspace.review() }
            .buttonStyle(MorrowButtonStyle()).disabled(workspace.busy)
            .accessibilityIdentifier("schedule.recheck-conflicts")
        Button("Edit draft") { session.request(workspace.isEditing ? .editing : .schedule) }
            .buttonStyle(MorrowButtonStyle(quiet: true)).disabled(workspace.busy)
    }

    private func overlap(_ event: CalendarOccurrence) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(session.privateTitles ? "Busy" : event.title).morrowFont(13, weight: .medium)
            Text(SchedulingView.spanText(event.span)).morrowFont(12).foregroundStyle(Palette(scheme).muted)
            if !session.privateTitles {
                Text(calendarName(event)).morrowFont(11).foregroundStyle(Palette(scheme).muted)
            }
        }
        .padding(.vertical, 8)
        .accessibilityElement(children: .combine)
    }

    private var heading: String {
        guard let report = workspace.conflicts else { return "Check calendars" }
        if !report.overlaps.isEmpty { return "Scheduling conflict" }
        return report.isComplete ? "No overlaps" : "Incomplete calendar check"
    }

    private func calendarName(_ event: CalendarOccurrence) -> String {
        session.local?.calendars.first {
            $0.sourceID == event.identity.sourceID && $0.id == event.identity.calendarID
        }?.name ?? "Selected calendar"
    }
}
