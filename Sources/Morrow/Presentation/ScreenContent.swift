import SwiftUI
import MorrowCore

struct ScreenContent: View {
    let screen: ScreenID
    let session: ShellSession

    var body: some View {
        if let workspace = session.local {
            LocalScreenContent(screen: session.allowedScreen(screen), session: session, workspace: workspace)
        } else {
        switch screen {
        case .today, .empty, .offline, .active:
            MeetingsView(screen: screen, session: session)
        case .month, .tomorrow:
            CalendarView(screen: screen, session: session)
        case .rooms:
            RoomsView(session: session)
        default:
            #if DEBUG
            FeaturePreview(screen: screen, session: session)
            #else
            VStack(alignment: .leading, spacing: 18) {
                HeadingView(title: "A little more is on the way.", subtitle: "This feature is not available in this development build.")
                Button("Back to meetings") { session.request(.today) }.buttonStyle(MorrowButtonStyle())
            }
            #endif
        }
        }
    }
}
