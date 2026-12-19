import SwiftUI

struct ReminderListPicker: View {
    @Bindable var workspace: RemindersWorkspace

    var body: some View {
        MorrowPicker("Reminder list", selection: $workspace.selectedListID,
                     options: workspace.lists.map { MorrowOption($0.id, $0.title + " · " + $0.source) },
                     systemImage: "list.bullet")
            .disabled(workspace.isBusy)
            .accessibilityIdentifier("reminders.list")
            .onChange(of: workspace.selectedListID) { Task { await workspace.refresh() } }
    }
}
