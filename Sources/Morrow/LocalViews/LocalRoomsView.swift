import SwiftUI
import MorrowCore

struct LocalRoomsView: View {
    let session: ShellSession
    let workspace: LocalWorkspace
    @Environment(\.colorScheme) private var scheme
    @Environment(\.morrowTextScale) private var scale

    private var palette: Palette { Palette(scheme) }

    var body: some View {
        let rooms = workspace.state.rooms
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Text("Saved links").morrowFont(17, weight: .semibold).accessibilityAddTraits(.isHeader)
                Spacer(minLength: 4)
                Text(rooms.count == 1 ? "1 link" : "\(rooms.count) links")
                    .morrowFont(11, weight: .medium).foregroundStyle(palette.muted)
                    .accessibilityIdentifier("rooms.count")
                IconButton(title: "Search saved links", symbol: "magnifyingglass", identifier: "room.search") {
                    session.request(.search)
                }.keyboardShortcut("f", modifiers: .command)
            }
            if let error = workspace.actionError { NoteView(text: error, warning: true) }
            if let error = workspace.dataError, workspace.store == nil {
                NoteView(text: error.safeDescription, warning: true)
            } else if rooms.isEmpty {
                emptyState
            } else {
                ForEach(rooms) { room in
                    LocalRoomCard(room: room, workspace: workspace, session: session)
                }
            }
            let layout = scale > 1.4 ? AnyLayout(VStackLayout(spacing: 6)) : AnyLayout(HStackLayout(spacing: 8))
            layout {
                Button("Save a link", systemImage: "plus") {
                    workspace.editRoom(nil)
                    session.request(.roomEditor)
                }
                .buttonStyle(MorrowButtonStyle(primary: rooms.isEmpty, expands: true))
                .disabled(workspace.store == nil)
                .accessibilityIdentifier("room.add")
                Button("Start a call", systemImage: "video") { session.google?.begin() }
                    .buttonStyle(MorrowButtonStyle(quiet: true, expands: true))
                    .accessibilityIdentifier("google.start")
            }
        }
        .onDisappear { workspace.roomToDelete = nil }
    }

    private var emptyState: some View {
        HStack(spacing: 12) {
            Image(systemName: "bookmark")
                .morrowFont(17, weight: .medium).foregroundStyle(palette.accent)
                .frame(width: 38, height: 38)
                .background(palette.tint, in: .rect(cornerRadius: 11))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text("Save a meeting link").morrowFont(13, weight: .semibold)
                Text("Keep frequent calls on this Mac, even without calendar access.")
                    .morrowFont(12).foregroundStyle(palette.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading).padding(14)
        .background(palette.elevated, in: .rect(cornerRadius: 13))
        .overlay(RoundedRectangle(cornerRadius: 13).strokeBorder(palette.line))
    }
}
