import SwiftUI
import MorrowCore

struct ScreenContent: View {
    let screen: ScreenID
    let session: ShellSession

    var body: some View {
        if let workspace = session.local {
            LocalScreenContent(screen: session.allowedScreen(screen), session: session, workspace: workspace)
        } else {
            #if DEBUG
            switch screen {
            case .today, .empty, .offline, .active:
                MeetingsView(screen: screen, session: session)
            case .month, .tomorrow:
                CalendarView(screen: screen, session: session)
            case .rooms:
                RoomsView(session: session)
            default:
                FeaturePreview(screen: screen, session: session)
            }
            #else
            ContentUnavailableView("Calendar data unavailable", systemImage: "calendar.badge.exclamationmark", description: Text("Quit and reopen Morrow to reload your local data."))
            #endif
        }
    }
}
