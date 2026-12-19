import SwiftUI
import MorrowCore

struct ShortcutSettingsView: View {
    let session: ShellSession
    let shortcuts: GlobalShortcuts
    let conflict: Bool
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            if conflict {
                HeadingView(title: "Shortcut unavailable")
                NoteView(text: shortcuts.error ?? "That shortcut is unavailable.", warning: true)
                PreferenceGroup(title: "") {
                    LabeledContent("Requested", value: shortcuts.candidate?.display ?? "None")
                    Divider()
                    LabeledContent("Still active", value: shortcuts.candidateAction.flatMap { shortcuts.bindings[$0]?.display } ?? "No previous shortcut")
                }
                Button("Keep previous shortcut") {
                    shortcuts.keepPrevious()
                    session.requestSettings(.shortcuts)
                }
                .buttonStyle(MorrowButtonStyle(primary: true))
                .accessibilityIdentifier("shortcut.keep")
            } else {
                HeadingView(title: "Shortcuts", subtitle: "These optional keyboard shortcuts work in any app while Morrow is running.")
                PreferenceGroup(title: "From any app") {
                    ForEach(ShortcutAction.allCases) { action in
                        if action != ShortcutAction.allCases.first { Divider() }
                        shortcut(action)
                    }
                    if let error = shortcuts.error { NoteView(text: error, warning: true) }
                }
                PreferenceGroup(title: "While Morrow is active") {
                    keyBinding("Meetings", chord: "⌘1")
                    Divider()
                    keyBinding("Calendar", chord: "⌘2")
                    Divider()
                    keyBinding("Saved links", chord: "⌘3")
                    Divider()
                    keyBinding("Search", chord: "⌘F")
                    Divider()
                    keyBinding("Settings", chord: "⌘,")
                }
            }
        }
        .onDisappear { shortcuts.cancelRecording() }
    }

    private func shortcut(_ action: ShortcutAction) -> some View {
        let current = shortcuts.bindings[action]
        let recording = shortcuts.recording == action
        let candidate = shortcuts.candidateAction == action ? shortcuts.candidate : nil
        let buttonTitle = current == nil ? "Set shortcut" : "Change shortcut"
        return VStack(alignment: .leading, spacing: 8) {
            keyBinding(action.title, chord: current?.display ?? "Not set")
            if recording {
                Label("Press a key combination", systemImage: "keyboard")
                    .morrowFont(12, weight: .semibold)
                    .foregroundStyle(Palette(scheme).accent)
                PreferenceCaption(text: "Hold Command (⌘) or Control (⌃) and press another key. Press Escape to cancel.")
                    .accessibilityIdentifier("shortcut.instructions")
                Button("Cancel", action: shortcuts.cancelRecording)
                    .buttonStyle(MorrowButtonStyle())
                    .accessibilityIdentifier("shortcut.cancel")
            } else if let candidate {
                keyBinding("New shortcut", chord: candidate.display)
                PreferenceActions {
                    Button("Save shortcut", action: shortcuts.saveCandidate)
                        .accessibilityIdentifier("shortcut.save")
                    Button("Cancel", action: shortcuts.keepPrevious)
                        .accessibilityIdentifier("shortcut.discard")
                }
                .buttonStyle(MorrowButtonStyle())
            } else {
                PreferenceCaption(text: action == .openMenu
                                  ? "Show the Meetings tab in the menu bar."
                                  : "Open the link for your next scheduled Google Meet.")
                PreferenceActions {
                    Button(buttonTitle, systemImage: "keyboard") { shortcuts.record(action) }
                        .accessibilityLabel("\(buttonTitle) for \(action.title)")
                        .accessibilityIdentifier("shortcut.record." + action.rawValue)
                    if current != nil {
                        Button("Remove") { shortcuts.remove(action) }
                            .accessibilityLabel("Remove shortcut for \(action.title)")
                            .accessibilityIdentifier("shortcut.remove." + action.rawValue)
                    }
                }
                .buttonStyle(MorrowButtonStyle())
            }
        }
    }

    private func keyBinding(_ title: String, chord: String) -> some View {
        HStack(spacing: 12) {
            Text(title).morrowFont(13, weight: .medium)
            Spacer()
            Text(chord)
                .morrowFont(12, weight: .medium)
                .foregroundStyle(Palette(scheme).muted)
                .padding(.horizontal, 8).padding(.vertical, 3)
                .background(Palette(scheme).soft, in: .rect(cornerRadius: 6))
        }
        .accessibilityElement(children: .combine)
    }
}
