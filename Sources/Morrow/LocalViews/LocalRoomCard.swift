import SwiftUI
import MorrowCore

struct LocalRoomCard: View {
    let room: SavedRoom
    let workspace: LocalWorkspace
    let session: ShellSession
    @Environment(\.colorScheme) private var scheme
    @Environment(\.morrowTextScale) private var scale
    @State private var copied = false
    @FocusState private var keepFocused: Bool

    private var palette: Palette { Palette(scheme) }
    private var confirming: Bool { workspace.roomToDelete?.id == room.id }
    private var host: String {
        let provider = room.link.provider?.rawValue ?? "Web link"
        return room.hostLabel.isEmpty ? provider : provider + " · " + room.hostLabel
    }
    private var route: String {
        guard let meetings = session.meetings else { return "System default browser" }
        return meetings.routeName(meetings.preferences.route(for: room.link, roomID: room.id))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 10) {
                let tint = room.link.isGoogleMeet ? palette.provider(.google) : palette.accent
                Image(systemName: room.link.isGoogleMeet ? "video.fill" : "link")
                    .morrowFont(14, weight: .medium).foregroundStyle(tint)
                    .frame(width: 34, height: 34)
                    .background(tint.opacity(0.13), in: .rect(cornerRadius: 10))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Button(room.name, action: edit)
                        .buttonStyle(.plain).morrowFont(13, weight: .semibold)
                        .fixedSize(horizontal: false, vertical: true).help("Edit saved link")
                        .disabled(confirming)
                    Text(host).morrowFont(11).foregroundStyle(palette.muted)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if !confirming { options }
            }
            if confirming {
                confirmation
            } else {
                link
                let layout = scale > 1.35 ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4)) : AnyLayout(HStackLayout(spacing: 6))
                layout {
                    Text(route).morrowFont(11).foregroundStyle(palette.muted)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Button(room.link.isGoogleMeet ? "Join" : "Open link", systemImage: "arrow.up.right") {
                        session.openRoom(room)
                    }
                    .buttonStyle(MorrowButtonStyle(expands: scale > 1.35))
                    .accessibilityLabel(room.link.openingLabel)
                    .accessibilityIdentifier("room.open." + room.id)
                }
            }
        }
        .padding(12)
        .background(palette.elevated, in: .rect(cornerRadius: 13))
        .overlay(RoundedRectangle(cornerRadius: 13).strokeBorder(confirming ? palette.tintLine : palette.line))
    }

    private var options: some View {
        Menu {
            Button("Choose browser", systemImage: "globe") { session.openRoom(room, chooseDestination: true) }
            Button("Edit bookmark", systemImage: "pencil", action: edit)
            Divider()
            Button("Remove bookmark", systemImage: "trash", role: .destructive) { workspace.roomToDelete = room }
        } label: {
            Label("Options for " + room.name, systemImage: "ellipsis").labelStyle(.iconOnly)
        }
        .menuStyle(.borderlessButton).menuIndicator(.hidden)
        .frame(width: 28, height: 28)
        .background(palette.soft, in: .rect(cornerRadius: 8))
        .accessibilityLabel("Options for " + room.name)
        .accessibilityIdentifier("room.options." + room.id)
        .help("Saved link options")
    }

    private var link: some View {
        HStack(spacing: 6) {
            Text(room.link.value).morrowFont(11, design: .monospaced)
                .foregroundStyle(palette.muted).lineLimit(1).truncationMode(.middle)
                .textSelection(.enabled).help(room.link.value)
                .frame(maxWidth: .infinity, alignment: .leading)
            IconButton(title: copied ? "Copied" : "Copy link", symbol: copied ? "checkmark" : "square.on.square",
                       selected: copied, identifier: "room.copy." + room.id) {
                workspace.copy(room.link)
                copied = true
            }
            .task(id: copied) {
                guard copied else { return }
                try? await Task.sleep(for: .seconds(2))
                if !Task.isCancelled { copied = false }
            }
        }
        .padding(.leading, 9).padding(.trailing, 2).padding(.vertical, 2)
        .background(palette.soft, in: .rect(cornerRadius: 8))
    }

    private var confirmation: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Remove this saved link from this Mac? Calendar events stay unchanged.")
                .morrowFont(12).foregroundStyle(palette.muted)
            HStack {
                Button("Keep") { workspace.roomToDelete = nil }
                    .buttonStyle(MorrowButtonStyle(expands: true)).focused($keepFocused)
                Button("Remove", systemImage: "trash", role: .destructive) {
                    workspace.deleteRoom(room)
                    workspace.roomToDelete = nil
                }
                .buttonStyle(MorrowButtonStyle(expands: true))
                .accessibilityIdentifier("room.confirm-delete")
            }
        }
        .onAppear { keepFocused = true }
    }

    private func edit() {
        workspace.editRoom(room)
        session.request(.roomEditor)
    }
}
