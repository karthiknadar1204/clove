import SwiftUI
import MorrowCore

struct LocalAgendaView: View {
    let session: ShellSession
    let workspace: LocalWorkspace
    @Environment(\.colorScheme) private var scheme
    private var refreshing: Bool { workspace.isRefreshing || session.google?.syncing == true }
    private var day: LocalDay { LocalDay(containing: .now, in: .current) }
    var body: some View {
        VStack(alignment: .leading, spacing: session.attention?.agendaDensity == .compact ? 8 : 12) {
            if workspace.isLoading { ProgressView("Opening local agenda…").frame(maxWidth: .infinity) }
            else if let error = workspace.dataError, workspace.store == nil { recovery(error) }
            else if !session.hasCompletedOnboarding {
                HeadingView(title: "Welcome to Morrow", subtitle: "Connect a calendar or start with your saved links.")
                Button("Get started") { session.request(.source) }.buttonStyle(MorrowButtonStyle(primary: true)).accessibilityIdentifier("onboarding.start")
                Button("Use saved links first") { session.hasCompletedOnboarding = true; session.request(.rooms) }.buttonStyle(MorrowButtonStyle())
            } else {
                let projection = workspace.projection
                let events = projection.on(day)
                agendaHeader(eventCount: events.count)
                if workspace.canReadAgenda {
                    CalendarSyncNotice(workspace: workspace, session: session)
                    if let error = workspace.dataError { NoteView(text: error.safeDescription, warning: true) }
                    if let next = projection.nextCall(now: .now) { LocalNextCard(event: next, session: session) }
                    eventList(events, projection: projection)
                } else {
                    NoteView(text: "Connect a calendar to see your agenda. You can still use saved links.")
                    HStack(spacing: 8) {
                        Button("Connect Apple Calendar") { session.request(.permission) }
                            .accessibilityIdentifier("calendar.connect")
                        Button("Connect Google Calendar") { session.request(.providerPicker) }
                            .accessibilityIdentifier("calendar.connect-google")
                    }
                    .buttonStyle(MorrowButtonStyle(expands: true))
                }
            }
        }
    }

    private func agendaHeader(eventCount: Int) -> some View {
        HStack(spacing: 3) {
            VStack(alignment: .leading, spacing: 3) {
                Text(Date.now.formatted(.dateTime.weekday(.wide).month(.wide).day()))
                    .morrowFont(18, weight: .semibold).tracking(-0.4)
                    .fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                if workspace.canReadAgenda {
                    Text(eventCount == 1 ? "1 event today" : "\(eventCount) events today")
                        .morrowFont(11).foregroundStyle(Palette(scheme).muted).accessibilityIdentifier("agenda.event-count")
                }
            }
            Spacer(minLength: 0)
            IconButton(title: "Search meetings and links", symbol: "magnifyingglass", identifier: "agenda.search") {
                session.request(.search)
            }.keyboardShortcut("f", modifiers: .command)
            if workspace.canReadAgenda {
                IconButton(title: "Filter calendars", symbol: "line.3.horizontal.decrease.circle", identifier: "agenda.filter") {
                    session.requestSettings(.calendarSettings)
                }
                if refreshing {
                    ProgressView().controlSize(.small).frame(width: 28, height: 28).accessibilityLabel("Refreshing calendars")
                } else {
                    IconButton(title: "Refresh", symbol: "arrow.clockwise", identifier: "agenda.refresh") {
                        workspace.requestRefresh()
                        session.google?.requestRefresh(force: true)
                    }
                }
            }
        }
    }

    private func eventList(_ items: [CanonicalOccurrence], projection: AgendaProjection) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            if items.isEmpty {
                Label(emptyMessage, systemImage: "calendar")
                    .morrowFont(12).foregroundStyle(Palette(scheme).muted)
                    .frame(maxWidth: .infinity, alignment: .center).padding(.vertical, 18)
            }
            ForEach(items) { event in
                if event.id != items.first?.id { Divider().overlay(Palette(scheme).line) }
                LocalEventRow(event: event, origin: .meetings, session: session, projection: projection)
            }
        }
        .padding(.horizontal, 11).padding(.vertical, 2)
        .background(Palette(scheme).elevated, in: .rect(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Palette(scheme).line))
    }

    private var emptyMessage: String {
        if refreshing { return "Refreshing calendars…" }
        if workspace.hasStaleSources || workspace.dataError != nil { return "No events available for today" }
        return "No events scheduled today"
    }

    private func recovery(_ error: LocalDataError) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HeadingView(title: "Couldn’t open local data", subtitle: error.safeDescription)
            Button("Retry opening local data") { Task { await session.startLocalWorkspace() } }.buttonStyle(MorrowButtonStyle(primary: true))
            Button("Show local data files") { workspace.revealData() }.buttonStyle(MorrowButtonStyle())
            Text("Keep the database and any pre-migration backup. No files are automatically deleted or replaced.").morrowFont(11)
        }
    }
}
