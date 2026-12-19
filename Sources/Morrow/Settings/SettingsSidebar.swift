import SwiftUI
import MorrowCore

struct SettingsSidebar: View {
    let selected: ScreenID
    let session: ShellSession
    @Environment(\.colorScheme) private var scheme
    @Environment(\.morrowTextScale) private var scale
    @State private var hovered: ScreenID?

    var body: some View {
        ViewThatFits(in: .vertical) {
            contents.fixedSize(horizontal: false, vertical: true)
            ScrollViewReader { reader in
                ScrollView { contents }
                    .accessibilityIdentifier("settings.sidebar")
                    .onAppear { reader.scrollTo(selected, anchor: .center) }
            }
        }
        .frame(width: 188 + (scale - 1) * 66)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(Palette(scheme).soft)
    }

    private var contents: some View {
        let palette = Palette(scheme)
        return VStack(alignment: .leading, spacing: 1) {
            HStack(spacing: 9) {
                Image(systemName: "circle.hexagongrid")
                    .morrowFont(20, weight: .semibold)
                    .foregroundStyle(palette.onAccent)
                    .padding(6)
                    .background(palette.accent.gradient, in: .rect(cornerRadius: 10))
                    .accessibilityHidden(true)
                Text("morrow").morrowFont(17, weight: .semibold).tracking(-0.6)
            }
            .padding(.leading, 8)
            .padding(.vertical, 8)
            section("Preferences", screens: [.general, .appearance, .shortcuts])
            section("Meetings", screens: [.accounts, .calendarSettings, .notifications, .routing, .linkRules])
            section("Morrow", screens: [.licenseSettings, .privacy, .diagnostics, .update])
        }
        .padding(12)
    }

    private func section(_ title: String, screens: [ScreenID]) -> some View {
        let palette = Palette(scheme)
        return VStack(alignment: .leading, spacing: 2) {
            Text(title).morrowFont(11, weight: .medium).foregroundStyle(palette.muted)
                .padding(.leading, 10).padding(.top, 11).padding(.bottom, 3)
                .accessibilityAddTraits(.isHeader)
            ForEach(screens) { screen in
                let item = label(screen)
                let active = selected == screen
                Button {
                    session.requestSettings(screen)
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: item.symbol)
                            .frame(width: 18 * scale)
                            .foregroundStyle(active ? palette.onAccent : palette.muted)
                            .accessibilityHidden(true)
                        Text(item.title).morrowFont(12.5, weight: active ? .semibold : .medium)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .foregroundStyle(active ? palette.onAccent : palette.ink)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(active ? palette.accent : (hovered == screen ? palette.line : .clear), in: .rect(cornerRadius: 8))
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .onHover { inside in
                    if inside { hovered = screen }
                    else if hovered == screen { hovered = nil }
                }
                .accessibilityLabel(item.title)
                .accessibilityAddTraits(active ? [.isSelected] : [])
                .accessibilityIdentifier("settings.nav." + screen.rawValue)
                .id(screen)
            }
        }
    }

    private func label(_ screen: ScreenID) -> (title: String, symbol: String) {
        switch screen {
        case .general: ("General", "gearshape")
        case .licenseSettings: ("License", "key")
        case .accounts: ("Accounts", "person.crop.circle")
        case .calendarSettings: ("Calendars", "calendar")
        case .routing: ("Destinations", "safari")
        case .linkRules: ("Link rules", "link")
        case .shortcuts: ("Shortcuts", "keyboard")
        case .notifications: ("Reminders", "bell")
        case .appearance: ("Appearance", "circle.lefthalf.filled")
        case .privacy: ("Privacy", "hand.raised")
        case .diagnostics: ("Diagnostics", "waveform.path.ecg")
        default: ("Updates", "arrow.triangle.2.circlepath")
        }
    }
}
