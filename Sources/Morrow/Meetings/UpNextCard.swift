import SwiftUI

struct UpNextCard: View {
    let event: AgendaItem
    let active: Bool
    let session: ShellSession
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(active ? "SCHEDULED NOW" : "UP NEXT").morrowFont(10, weight: .semibold).tracking(1.1)
                Spacer()
                Label(active ? "18 minutes left" : "in 8 minutes", systemImage: "clock").morrowFont(10.5)
            }.foregroundStyle(Palette(scheme).accent)
            Text(session.privateTitles ? "Your next meeting" : event.title)
                .morrowFont(22, weight: .semibold).tracking(-0.55)
                .fixedSize(horizontal: false, vertical: true)
            Label("10:00–10:30 · Google Meet", systemImage: "clock")
                .morrowFont(11.5).foregroundStyle(Palette(scheme).muted)
            HStack(spacing: 8) {
                HStack(spacing: -4) {
                    Text("N").frame(width: 20, height: 20).background(Palette(scheme).accent.opacity(0.25), in: .circle)
                    Text("S").frame(width: 20, height: 20).background(.orange.opacity(0.25), in: .circle)
                }.morrowFont(8, weight: .semibold).accessibilityHidden(true)
                Text("2 guests · Work account").morrowFont(11).foregroundStyle(Palette(scheme).muted)
            }
            HStack(spacing: 8) {
                Button("Join meeting", systemImage: "arrow.up.right") { session.unavailable("Joining a meeting", phase: 4) }
                    .buttonStyle(MorrowButtonStyle(primary: true)).accessibilityIdentifier("meeting.join")
                Button("Details") { session.request(.event) }.frame(maxWidth: .infinity).buttonStyle(MorrowButtonStyle(expands: true))
            }.padding(.top, 2)
        }
        .padding(16).background(Palette(scheme).tint, in: .rect(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Palette(scheme).tintLine))
    }
}
