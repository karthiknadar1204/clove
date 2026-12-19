import SwiftUI

struct SavedLinkForm: View {
    @Binding var name: String
    @Binding var url: String
    @Binding var host: String
    let editing: Bool
    var error: String?
    var canSave = true
    let cancel: () -> Void
    let save: () -> Void
    var remove: (() -> Void)?
    @State private var moreOptions = false
    @FocusState private var nameFocused: Bool
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ComposerHeading(title: editing ? "Edit saved link" : "Save a link", backLabel: "Saved links", back: cancel)
            FormField(title: "Name", text: $name, identifier: "room.name", placeholder: "Team standup")
                .focused($nameFocused)
            FormField(title: "Meeting link", text: $url, identifier: "room.url", placeholder: "https://meet.google.com/…")
            DisclosureGroup("More options", isExpanded: $moreOptions) {
                FormField(title: "Host label", text: $host, identifier: "room.host", placeholder: "Work account")
                    .padding(.top, 8)
            }
            .morrowFont(12, weight: .medium)
            if let error {
                NoteView(text: error, warning: true).accessibilityIdentifier("room.error")
            }
            Label("Saved on this Mac. No calendar event is created.", systemImage: "desktopcomputer")
                .morrowFont(11).foregroundStyle(Palette(scheme).muted)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) {
                Button("Cancel", action: cancel).buttonStyle(MorrowButtonStyle())
                Button(editing ? "Save changes" : "Save link", action: save)
                    .buttonStyle(MorrowButtonStyle(primary: true)).disabled(!canSave)
                    .keyboardShortcut(.defaultAction).accessibilityIdentifier("room.save")
            }
            if let remove {
                Button("Remove saved link", systemImage: "trash", role: .destructive, action: remove)
                    .buttonStyle(MorrowButtonStyle(quiet: true, expands: true))
                    .accessibilityIdentifier("room.delete")
            }
        }
        .onAppear {
            moreOptions = !host.isEmpty
            nameFocused = true
        }
    }
}
