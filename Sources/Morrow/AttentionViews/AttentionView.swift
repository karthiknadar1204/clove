import SwiftUI
import MorrowCore

struct AttentionView: View {
    let screen: ScreenID
    let session: ShellSession
    @Bindable var workspace: AttentionWorkspace

    var body: some View {
        switch screen {
        case .notificationBlocked: AttentionPermissionView(session: session, workspace: workspace)
        case .autoOpen: AttentionAutoOpenView(session: session, workspace: workspace)
        case .active: AttentionActiveView(session: session, workspace: workspace)
        case .notifications: AttentionPreferencesView(session: session, workspace: workspace)
        case .fullAlert: AttentionFullScreenView(session: session, workspace: workspace)
        default: AttentionReminderView(screen: screen, session: session, workspace: workspace)
        }
    }
}
