import SwiftUI
import MorrowCore

struct MainTabs: View {
    let screen: ScreenID
    let session: ShellSession
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(spacing: 3) {
            ForEach(MainTab.allCases) { tab in
                Button { session.request(tab.screen) } label: {
                    Label(tab.rawValue, systemImage: tab.symbol)
                        .morrowFont(12, weight: .medium)
                        .frame(maxWidth: .infinity).frame(minHeight: 30)
                        .foregroundStyle(selected(tab) ? Palette(scheme).accent : Palette(scheme).muted)
                        .background(selected(tab) ? Palette(scheme).elevated : .clear, in: .rect(cornerRadius: 7))
                        .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(selected(tab) ? Palette(scheme).tintLine : .clear))
                        .contentShape(.rect(cornerRadius: 7))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("tab.\(tab.id)")
                .accessibilityAddTraits(selected(tab) ? [.isSelected] : [])
                .keyboardShortcut(KeyEquivalent(Character(String(MainTab.allCases.firstIndex(of: tab).map { $0 + 1 } ?? 1))), modifiers: .command)
            }
        }
        .padding(3).background(Palette(scheme).soft, in: .rect(cornerRadius: 10))
    }

    private func selected(_ tab: MainTab) -> Bool {
        switch tab {
        case .meetings: screen != .month && screen != .tomorrow && screen != .rooms
        case .calendar: screen == .month || screen == .tomorrow
        case .rooms: screen == .rooms
        }
    }
}
