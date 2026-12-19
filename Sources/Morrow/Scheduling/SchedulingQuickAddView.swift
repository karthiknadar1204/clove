import SwiftUI
import MorrowCore

struct SchedulingQuickAddView: View {
    let session: ShellSession
    @Bindable var workspace: SchedulingWorkspace
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ComposerHeading(title: "Quick add", backLabel: "Back to meetings") { session.request(.today) }
            FormField(title: "Meeting, date, time and duration", text: $workspace.quickText,
                      identifier: "schedule.quick-text", placeholder: "Design review tomorrow at 11am for 45m")
                .onSubmit { workspace.parseQuickAdd() }
            Text("Use today, tomorrow or on YYYY-MM-DD. Enter a 24-hour or am/pm time, then a duration like 30m or 1h.")
                .morrowFont(12).foregroundStyle(Palette(scheme).muted).fixedSize(horizontal: false, vertical: true)
            Label(workspace.timeZoneID, systemImage: "globe")
                .morrowFont(12, weight: .medium).foregroundStyle(Palette(scheme).accent)
            Button("Preview draft") { workspace.parseQuickAdd() }
                .buttonStyle(MorrowButtonStyle(primary: true)).disabled(workspace.busy)
                .accessibilityIdentifier("schedule.parse-quick-add")
            if !workspace.quickCandidates.isEmpty {
                Text(workspace.quickCandidates.count > 1 ? "Choose a date and time" : "Your draft")
                    .morrowFont(13, weight: .semibold).accessibilityAddTraits(.isHeader)
                ForEach(workspace.quickCandidates, id: \.start) { value in
                    ComposerGroup {
                        Text(value.title).morrowFont(13, weight: .medium).padding(.top, 6)
                        Text(SchedulingView.spanText(.timed(start: value.start, end: value.end, timeZoneID: value.timeZoneID)))
                            .morrowFont(12).textSelection(.enabled).padding(.vertical, 6)
                        Divider()
                        ComposerAction(title: "Use this draft", symbol: "calendar", accessory: "chevron.right") {
                            workspace.chooseQuickAdd(value)
                        }
                        .accessibilityIdentifier("schedule.choose-quick-add")
                    }
                }
                Text("You can edit and review the draft before saving.")
                    .morrowFont(11).foregroundStyle(Palette(scheme).muted)
            }
            Button("Use the full form", systemImage: "calendar.badge.plus", action: workspace.openFullForm)
            .buttonStyle(MorrowButtonStyle(quiet: true))
        }
    }
}
