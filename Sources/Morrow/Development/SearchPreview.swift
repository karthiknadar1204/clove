#if DEBUG
import SwiftUI
import MorrowCore

struct SearchPreview: View {
    let screen: ScreenID
    @Bindable var session: ShellSession

    var body: some View {
        VStack(alignment: .leading, spacing: 17) {
            HeadingView(title: "A meeting, a room,\na little less searching.")
            FormField(title: "Search sample meetings and saved rooms", text: $session.search, identifier: "search.input")
            if screen == .searchEmpty || matchingEvents.isEmpty && !session.search.isEmpty {
                HeadingView(title: "No matches in the synced range.", subtitle: "Try another title or choose a date. This preview searches only the sample events.")
                Button("Choose a date") { session.request(.month) }.buttonStyle(MorrowButtonStyle())
            } else {
                ForEach(matchingEvents) { EventRow(event: $0, session: session) }
            }
            NoteView(text: "Loaded date ranges will be labeled when real calendar search is implemented.")
        }.padding(.top, 8)
    }
    private var matchingEvents: [AgendaItem] {
        session.events.filter { session.search.isEmpty || $0.title.localizedStandardContains(session.search) }
    }
}
#endif
