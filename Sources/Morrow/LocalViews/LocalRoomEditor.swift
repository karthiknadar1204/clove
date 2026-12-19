import SwiftUI

struct LocalRoomEditor: View {
    let session: ShellSession
    @Bindable var workspace: LocalWorkspace

    var body: some View {
        SavedLinkForm(name: $workspace.roomName, url: $workspace.roomURL, host: $workspace.roomHost,
                      editing: workspace.editingRoomID != nil,
                      error: workspace.actionError ?? (workspace.store == nil ? workspace.dataError?.safeDescription : nil),
                      canSave: workspace.store != nil,
                      cancel: { close() },
                      save: { save() },
                      remove: removalAction)
    }

    private var removalAction: (() -> Void)? {
        guard workspace.editingRoomID != nil else { return nil }
        return { remove() }
    }

    private func close() {
        session.request(.rooms)
    }

    private func save() {
        let name = workspace.roomName
        let url = workspace.roomURL
        let host = workspace.roomHost
        let id = workspace.editingRoomID
        workspace.saveRoom {
            guard workspace.editingRoomID == id, workspace.roomName == name,
                  workspace.roomURL == url, workspace.roomHost == host else { return }
            workspace.editingRoomID = nil
            workspace.roomName = ""
            workspace.roomURL = ""
            workspace.roomHost = ""
            if session.model.screen == .roomEditor { close() }
        }
    }

    private func remove() {
        workspace.roomToDelete = workspace.state.rooms.first { $0.id == workspace.editingRoomID }
        close()
    }
}
