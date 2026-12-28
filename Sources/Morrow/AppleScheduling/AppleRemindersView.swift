import SwiftUI
import AppKit
import MorrowCore

struct AppleRemindersView: View {
    let screen: ScreenID
    let session: ShellSession
    @Bindable var workspace: RemindersWorkspace
    @State private var confirmingSeparateReminder = false
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if workspace.permission == .notDetermined {
                HeadingView(title: "Apple Reminders", subtitle: workspace.awaitingPermission
                    ? "macOS hasn’t confirmed access yet. Check again or reopen Morrow."
                    : "macOS will ask for access when you continue.")
            } else {
                ComposerHeading(title: heading, backLabel: "Back to meetings") { session.request(.today) }
                recovery
            }
            #if DEBUG
            if workspace.controlled { NoteView(text: "CONTROLLED REMINDERS FIXTURE · No Apple data is changed.") }
            #endif
            if workspace.permission != .granted || screen == .reminderPermission {
                permission
            } else if screen == .newReminder {
                if workspace.reviewing { review }
                else { ReminderComposer(workspace: workspace) { session.request(.reminders) } }
            } else {
                list
            }
            if !workspace.error.isEmpty { NoteView(text: workspace.error, warning: true).accessibilityIdentifier("reminders.error") }
            if workspace.isBusy { ProgressView("Updating Reminders").controlSize(.small) }
        }
        .task { await workspace.start() }
        .confirmationDialog("Continue with a separate reminder?", isPresented: $confirmingSeparateReminder) {
            Button("Continue with a separate reminder") { Task { await workspace.finishCheckingUncertainCreate() } }
            Button("Keep checking", role: .cancel) { }
        } message: {
            Text("Check Apple Reminders first. If Apple saved the original, saving again creates a duplicate.")
        }
    }

    private var heading: String {
        guard screen == .newReminder, workspace.permission == .granted else { return "Apple Reminders" }
        return workspace.reviewing ? "Review reminder" : "New reminder"
    }

    @ViewBuilder private var recovery: some View {
        if workspace.uncertainCreate?.result != nil {
            NoteView(text: "Apple saved the reminder. Keep the receipt locally to finish.", warning: true)
            Button("Keep saved reminder receipt") { Task { await workspace.keepSavedReceipt() } }
                .buttonStyle(MorrowButtonStyle()).disabled(workspace.isBusy)
        } else if workspace.uncertainCreate != nil {
            NoteView(text: "Check Apple Reminders for the original before saving again.", warning: true)
            Button("Open Apple Reminders to check save", action: openAppleReminders).buttonStyle(MorrowButtonStyle())
            Button("I checked the original save") { confirmingSeparateReminder = true }
                .buttonStyle(MorrowButtonStyle()).disabled(workspace.isBusy)
        }
    }

    private var permission: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("View and manage reminders alongside your meetings. Calendar access works independently.",
                  systemImage: "checklist")
                .morrowFont(12).foregroundStyle(Palette(scheme).muted)
                .fixedSize(horizontal: false, vertical: true)
            if workspace.permission == .notDetermined {
                Button(workspace.awaitingPermission ? "Check access" : "Continue") {
                    Task {
                        if workspace.awaitingPermission { await workspace.start() }
                        else { await workspace.requestAccess() }
                        if workspace.permission == .granted { session.request(.reminders) }
                    }
                }
                .buttonStyle(MorrowButtonStyle(primary: true)).disabled(workspace.isBusy)
                .accessibilityIdentifier("reminders.allow")
            } else if workspace.permission == .granted {
                Button("Show reminders") { session.request(.reminders) }.buttonStyle(MorrowButtonStyle(primary: true))
            } else {
                NoteView(text: "In System Settings, open Privacy & Security → Reminders and enable Morrow.", warning: true)
                Button("Open Reminders privacy settings") {
                    if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Reminders") {
                        NSWorkspace.shared.open(url)
                    }
                }
                .buttonStyle(MorrowButtonStyle(primary: true)).accessibilityIdentifier("reminders.settings")
                Button("Check permission again") { Task { await workspace.start() } }.buttonStyle(MorrowButtonStyle())
            }
        }
    }

    @ViewBuilder private var list: some View {
        if workspace.lists.isEmpty {
            NoteView(text: "Create a writable list in Apple Reminders, then refresh.")
        } else {
            ReminderListPicker(workspace: workspace)
            Button("New reminder", systemImage: "plus") {
                workspace.reviewing = false
                session.request(.newReminder)
            }
            .buttonStyle(MorrowButtonStyle(primary: true)).disabled(workspace.isBusy)
            .accessibilityIdentifier("reminders.new")
            if let completed = workspace.lastCompleted {
                completion(completed)
            }
            if let saved = workspace.lastSaved, saved.id != workspace.lastCompleted?.id, saved.draft.listID == workspace.selectedListID {
                DetailPair(label: "Saved", value: saved.draft.title).accessibilityIdentifier("reminders.saved")
            }
            if workspace.items.isEmpty && !workspace.isBusy {
                Label("No open reminders", systemImage: "checkmark.circle")
                    .morrowFont(13, weight: .medium)
                    .foregroundStyle(Palette(scheme).muted)
                    .frame(maxWidth: .infinity).padding(.vertical, 16)
            } else if !workspace.items.isEmpty {
                ComposerGroup {
                    ForEach(workspace.items) { item in
                        if item.id != workspace.items.first?.id { Divider() }
                        reminderRow(item)
                    }
                }
            }
        }
        ComposerGroup {
            ComposerAction(title: "Refresh reminders", symbol: "arrow.clockwise", accessory: "chevron.right") {
                Task { await workspace.start() }
            }
            .disabled(workspace.isBusy).accessibilityIdentifier("reminders.refresh")
            Divider()
            ComposerAction(title: "Open Apple Reminders", symbol: "checklist", accessory: "arrow.up.right",
                           action: openAppleReminders)
        }
    }

    private func reminderRow(_ item: ReminderItem) -> some View {
        let due = item.draft.dueDate?.formatted(date: .abbreviated, time: .shortened)
        let repeatText = item.isRecurring ? "Repeating reminder" : nil
        return Button {
            Task { await workspace.complete(item) }
        } label: {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Image(systemName: "circle").morrowFont(16).foregroundStyle(Palette(scheme).accent)
                VStack(alignment: .leading, spacing: 3) {
                    Text(item.draft.title).morrowFont(13, weight: .medium)
                    if let due { Text(due).morrowFont(11).foregroundStyle(Palette(scheme).muted) }
                    if let repeatText {
                        Label(repeatText, systemImage: "repeat")
                            .morrowFont(11).foregroundStyle(Palette(scheme).muted)
                    }
                }
            }
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 8)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .disabled(workspace.isBusy)
        .accessibilityLabel("Complete " + item.draft.title)
        .accessibilityValue([due, repeatText].compactMap { $0 }.joined(separator: ", "))
        .accessibilityIdentifier("reminders.complete." + item.id)
        .help("Mark complete")
    }

    @ViewBuilder private func completion(_ item: ReminderItem) -> some View {
        Label("Completed " + item.draft.title, systemImage: "checkmark.circle")
            .morrowFont(12, weight: .medium)
            .accessibilityIdentifier("reminders.completed")
        if item.isRecurring {
            NoteView(text: "Open Apple Reminders to change the next repeat or undo completion.")
        } else {
            Button("Undo completion", systemImage: "arrow.uturn.backward") { Task { await workspace.undoCompletion() } }
                .buttonStyle(MorrowButtonStyle()).disabled(workspace.isBusy)
                .accessibilityIdentifier("reminders.undo")
        }
    }

    @ViewBuilder private var review: some View {
        let draft = workspace.preparedDraft
        ComposerGroup {
            DetailPair(label: "Title", value: draft.title)
            DetailPair(label: "List", value: workspace.selectedListName)
            Divider()
            DetailPair(label: "Due", value: draft.dueDate.map { SchedulingView.dateText($0, zone: draft.timeZoneID) } ?? "No due date")
            if draft.dueDate != nil { DetailPair(label: "Time zone", value: draft.timeZoneID) }
            DetailPair(label: "Priority", value: priorityLabel)
            if !draft.notes.isEmpty { DetailPair(label: "Notes", value: draft.notes) }
            if let rule = draft.recurrence {
                DetailPair(label: "Repeat", value: "\(rule.frequency.rawValue.capitalized), \(workspace.repeatCount) occurrences")
                if let due = draft.dueDate, let dates = try? rule.occurrences(start: due, timeZoneID: draft.timeZoneID, limit: 4) {
                    ForEach(dates, id: \.self) { date in
                        Text(SchedulingView.dateText(date, zone: draft.timeZoneID))
                            .morrowFont(11).padding(.vertical, 3).foregroundStyle(Palette(scheme).muted)
                    }
                }
            }
        }
        Text("Apple Reminders saves this item on your Mac. macOS manages account sync.")
            .morrowFont(12).foregroundStyle(Palette(scheme).muted)
        Button("Save reminder") {
            Task { if await workspace.create() { session.request(.reminders) } }
        }
        .buttonStyle(MorrowButtonStyle(primary: true)).disabled(workspace.isBusy || workspace.uncertainCreate != nil)
        .accessibilityIdentifier("reminders.save")
        Button("Edit reminder") { workspace.reviewing = false }.buttonStyle(MorrowButtonStyle()).disabled(workspace.isBusy)
    }

    private var priorityLabel: String {
        switch workspace.draft.priority { case 1: "High"; case 5: "Medium"; case 9: "Low"; default: "None" }
    }

    private func openAppleReminders() {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.reminders") else { return }
        NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
    }
}
