import SwiftUI

struct LocalAgendaActions: View {
    let session: ShellSession
    @Environment(\.morrowTextScale) private var scale

    var body: some View {
        let layout = scale > 1.35 ? AnyLayout(VStackLayout(spacing: 6)) : AnyLayout(HStackLayout(spacing: 8))
        return VStack(spacing: 6) {
            layout {
                Button("Start a call", systemImage: "video.fill") { session.google?.begin() }
                    .buttonStyle(MorrowButtonStyle(primary: true)).accessibilityIdentifier("google.start")
                Button("Schedule", systemImage: "calendar.badge.plus") { session.scheduling?.begin() }
                    .buttonStyle(MorrowButtonStyle(expands: true)).accessibilityIdentifier("schedule.begin")
            }
            layout {
                Button("Quick add", systemImage: "bolt") { session.scheduling?.beginQuickAdd() }.accessibilityIdentifier("schedule.quick-add")
                Button("Apple Reminders", systemImage: "checklist") { session.request(.reminders) }.accessibilityIdentifier("reminders.open")
            }.buttonStyle(MorrowButtonStyle(quiet: true, expands: true))
        }
    }
}
