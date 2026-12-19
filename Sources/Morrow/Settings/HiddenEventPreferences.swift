import SwiftUI

struct HiddenEventPreferences: View {
    let session: ShellSession
    let workspace: LocalWorkspace

    var body: some View {
        Button("Calendars", systemImage: "chevron.left") { session.requestSettings(.calendarSettings) }
            .buttonStyle(MorrowButtonStyle(quiet: true))
        HeadingView(title: "Hidden events", subtitle: "Restore an occurrence to your agenda without changing the original calendar event.")
        if workspace.state.hidden.isEmpty {
            PreferenceGroup(title: "") { Label("No hidden occurrences", systemImage: "eye") }
        } else {
            let events = workspace.readableState.snapshots.flatMap(\.events)
            PreferenceGroup(title: "Hidden in Morrow") {
                ForEach(workspace.state.hidden.sorted(), id: \.self) { id in
                    HStack {
                        Text(session.privateTitles ? "Hidden calendar occurrence" : events.first { $0.id == id }?.title ?? "Event no longer available")
                            .morrowFont(12.5).fixedSize(horizontal: false, vertical: true)
                        Spacer()
                        Button("Restore") { workspace.restore(id) }.buttonStyle(MorrowButtonStyle())
                    }
                }
            }
        }
    }
}
