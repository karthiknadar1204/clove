import SwiftUI

struct RoomsView: View {
    let session: ShellSession
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            MainTabs(screen: .rooms, session: session)
            HStack {
                HeadingView(title: "Saved links", subtitle: "A familiar place for your next conversation.")
                IconButton(title: "Search saved links", symbol: "magnifyingglass") { session.request(.search) }
            }.padding(.bottom, 17)
            VStack(spacing: 11) {
                ForEach(session.rooms) { room in RoomCard(room: room, session: session) }
                if session.rooms.isEmpty { NoteView(text: "Your meeting room bookmarks will appear here.") }
            }
            Divider().overlay(Palette(scheme).line).padding(.top, 14)
            HStack {
                Button("Add a room", systemImage: "plus") { session.request(.roomEditor) }.frame(maxWidth: .infinity).buttonStyle(MorrowButtonStyle(expands: true))
                Button("Start a call", systemImage: "video") { session.request(.instant) }.frame(maxWidth: .infinity).buttonStyle(MorrowButtonStyle(quiet: true))
            }.padding(.top, 14)
            HStack {
                Text(session.isDevelopment ? "Sample rooms on this Mac" : "Local meeting bookmarks")
                Spacer()
                Text("\(session.rooms.count) links")
            }.morrowFont(10).foregroundStyle(Palette(scheme).muted).padding(.top, 16)
        }
    }
}
