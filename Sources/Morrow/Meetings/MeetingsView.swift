import SwiftUI
import MorrowCore

struct MeetingsView: View {
    let screen: ScreenID
    let session: ShellSession
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            MainTabs(screen: .today, session: session)
            if screen == .offline {
                NoteView(text: "Work calendar is offline. Sample events from 09:40 are shown below.", warning: true).padding(.bottom, 16)
            }
            if screen == .empty || session.events.isEmpty {
                VStack(spacing: 18) {
                    Image(systemName: "sun.max").morrowFont(28).foregroundStyle(Palette(scheme).accent)
                    HeadingView(title: "A little breathing room.", subtitle: session.isDevelopment ? "No events in your selected calendars." : "Calendar connections will be available in a future build.")
                }.padding(.vertical, 30)
            } else {
                HStack(alignment: .top) {
                    HeadingView(title: "Wednesday, November 18", subtitle: "Your day, a little more together.")
                    Text("Today").morrowFont(10.5).foregroundStyle(Palette(scheme).muted)
                        .padding(6).overlay(RoundedRectangle(cornerRadius: 7).stroke(Palette(scheme).line))
                }.padding(.bottom, 17)
                if let next = session.events.first {
                    UpNextCard(event: next, active: screen == .active, session: session).padding(.bottom, 16)
                }
                HStack {
                    Text("Later today").morrowFont(10.5)
                    Spacer()
                    Button("Filter calendars") { session.request(.calendarSettings) }.buttonStyle(MorrowButtonStyle(quiet: true))
                }.foregroundStyle(Palette(scheme).muted)
                ForEach(session.events.dropFirst()) { event in
                    EventRow(event: event, session: session)
                    Divider().overlay(Palette(scheme).line)
                }
            }
            HStack(spacing: 8) {
                Button("Start a call", systemImage: "video") { session.request(.instant) }.frame(maxWidth: .infinity)
                Button("Schedule", systemImage: "plus") { session.request(.schedule) }.frame(maxWidth: .infinity)
            }.buttonStyle(MorrowButtonStyle(expands: true)).padding(.top, 15)
            HStack(spacing: 2) {
                Label(session.isDevelopment ? "Sample calendars" : "No calendars connected", systemImage: "circle.fill")
                    .morrowFont(10).foregroundStyle(Palette(scheme).muted)
                Spacer()
                Button("Quick add", systemImage: "command") { session.request(.quickAdd) }.buttonStyle(MorrowButtonStyle(quiet: true))
                Button("Search", systemImage: "magnifyingglass") { session.request(.search) }.buttonStyle(MorrowButtonStyle(quiet: true))
            }.padding(.top, 8)
        }
    }
}
