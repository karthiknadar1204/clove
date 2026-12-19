import SwiftUI
import MorrowCore

struct CalendarSyncNotice: View {
    let workspace: LocalWorkspace
    let session: ShellSession
    @Environment(\.colorScheme) private var scheme
    @State private var expanded = false

    var body: some View {
        let summary = workspace.syncSummary
        let palette = Palette(scheme)
        let reconnect = workspace.googleConnections.contains { account in
            account.health == .reconnect && summary.accounts.contains { $0.id == "google/" + account.id }
        }
        if !summary.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Button { expanded.toggle() } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "icloud.slash").accessibilityHidden(true)
                        Text(reconnect ? "Reconnect Google Calendar to sync" : summary.unavailableCount > 0 ? "Some calendars are unavailable" : "Some calendars are out of date")
                            .morrowFont(11.5, weight: .medium)
                            .multilineTextAlignment(.leading)
                        Spacer(minLength: 0)
                        Image(systemName: expanded ? "chevron.up" : "chevron.down")
                            .morrowFont(10, weight: .semibold).accessibilityHidden(true)
                    }.contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityValue(expanded ? "Expanded" : "Collapsed")
                .accessibilityHint("Show or hide calendar sync details")
                .accessibilityIdentifier("agenda.stale")
                if expanded {
                    ForEach(summary.accounts) { account in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(session.privateTitles ? "Calendar account" : account.name)
                                .morrowFont(11.5, weight: .medium)
                            Text("\(account.calendarCount == 1 ? "Last sync" : "Oldest of \(account.calendarCount) cached calendars") · \(account.oldestSuccess.formatted(date: .abbreviated, time: .shortened))")
                                .morrowFont(11)
                        }
                        .foregroundStyle(palette.ink)
                        .accessibilityElement(children: .combine)
                    }
                    if summary.unavailableCount > 0 {
                        Text("Some calendars have no saved events to display.").morrowFont(11)
                    }
                    Button("Manage accounts", systemImage: "person.crop.circle") { session.requestSettings(.accounts) }
                        .buttonStyle(MorrowButtonStyle())
                        .accessibilityIdentifier("agenda.accounts")
                }
            }
            .foregroundStyle(palette.warning)
            .padding(.horizontal, 11).padding(.vertical, 8)
            .background(palette.warningBackground, in: .rect(cornerRadius: 9))
        }
    }
}
