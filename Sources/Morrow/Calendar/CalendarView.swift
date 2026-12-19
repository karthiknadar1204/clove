import SwiftUI
import MorrowCore

struct CalendarView: View {
    let screen: ScreenID
    @Bindable var session: ShellSession
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(spacing: 0) {
            MainTabs(screen: .month, session: session)
            HStack {
                Text(monthTitle).morrowFont(16, weight: .semibold)
                Spacer()
                IconButton(title: "Previous month", symbol: "chevron.left", identifier: "calendar.previous") { session.moveMonth(-1) }
                Button("Today", action: reset).buttonStyle(MorrowButtonStyle(quiet: true)).accessibilityIdentifier("calendar.today")
                IconButton(title: "Next month", symbol: "chevron.right", identifier: "calendar.next") { session.moveMonth(1) }
            }.padding(.bottom, 10)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 7), spacing: 4) {
                ForEach(Array(["M", "T", "W", "T", "F", "S", "S"].enumerated()), id: \.offset) { _, label in
                    Text(label).morrowFont(10).foregroundStyle(Palette(scheme).muted).frame(height: 27).accessibilityHidden(true)
                }
                ForEach(Array(session.month.cells.enumerated()), id: \.offset) { _, day in
                    if let day {
                        Button { session.selectedDay = day } label: {
                            VStack(spacing: 1) {
                                Text(day, format: .number).morrowFont(12)
                                Circle().fill(day == session.selectedDay ? Palette(scheme).onAccent : Palette(scheme).accent)
                                    .frame(width: 3, height: 3).opacity([18, 19, 20, 23, 25].contains(day) && session.isDevelopment ? 1 : 0)
                            }.frame(width: 31, height: 31)
                                .foregroundStyle(day == session.selectedDay ? Palette(scheme).onAccent : Palette(scheme).ink)
                                .background(day == session.selectedDay ? Palette(scheme).accent : .clear, in: .rect(cornerRadius: 10))
                        }.buttonStyle(.plain).accessibilityLabel("\(monthTitle), day \(day)")
                            .accessibilityAddTraits(day == session.selectedDay ? [.isSelected] : [])
                    } else { Color.clear.frame(height: 31).accessibilityHidden(true) }
                }
            }.padding(.bottom, 16)
            Divider().overlay(Palette(scheme).line)
            HStack {
                Text(selectedDateTitle).morrowFont(11, weight: .medium)
                Spacer()
                Text(showsSampleDay ? "\(session.browsedEvents.count) sample events" : "No events").morrowFont(10.5).foregroundStyle(Palette(scheme).muted)
            }.padding(.top, 13).padding(.bottom, 5)
            if showsSampleDay {
                ForEach(session.browsedEvents) { event in EventRow(event: event, session: session); Divider().overlay(Palette(scheme).line) }
            } else {
                Text("A little breathing room.").foregroundStyle(Palette(scheme).muted).padding(.vertical, 26)
            }
            HStack {
                Button("Schedule", systemImage: "plus") { session.request(.schedule) }.frame(maxWidth: .infinity).buttonStyle(MorrowButtonStyle(expands: true))
                Button("Search", systemImage: "magnifyingglass") { session.request(.search) }.frame(maxWidth: .infinity).buttonStyle(MorrowButtonStyle(quiet: true))
            }.padding(.top, 14)
        }
    }

    private var showsSampleDay: Bool { session.isDevelopment && session.month == CalendarMonth(year: 2026, month: 11) && [18, 19].contains(session.selectedDay) }
    private var selectedDateTitle: String {
        let date = Calendar(identifier: .gregorian).date(from: DateComponents(year: session.month.year, month: session.month.month, day: session.selectedDay))
        return date?.formatted(.dateTime.weekday(.wide).month(.wide).day()) ?? "Selected day"
    }
    private var monthTitle: String {
        let date = Calendar(identifier: .gregorian).date(from: DateComponents(year: session.month.year, month: session.month.month, day: 1))
        return date?.formatted(.dateTime.month(.wide).year()) ?? "Calendar"
    }
    private func reset() {
        if session.isDevelopment { session.month = CalendarMonth(year: 2026, month: 11); session.selectedDay = 18 }
        else {
            let parts = Calendar.current.dateComponents([.year, .month, .day], from: .now)
            session.month = CalendarMonth(year: parts.year ?? 2026, month: parts.month ?? 1)
            session.selectedDay = parts.day ?? 1
        }
    }
}
