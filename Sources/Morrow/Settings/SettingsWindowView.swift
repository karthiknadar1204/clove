import SwiftUI
import MorrowCore

struct SettingsWindowView: View {
    @State private var picker = PickerPresentation()
    let initial: ScreenID
    let session: ShellSession
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let palette = Palette(scheme)
        HStack(spacing: 0) {
            SettingsSidebar(selected: initial, session: session)
            Divider()
            ScrollView {
                pane
                    .frame(maxWidth: 660, alignment: .leading)
                    .padding(26)
                    .frame(maxWidth: .infinity)
            }
            .accessibilityIdentifier("settings.detail")
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .morrowFont(13)
        .background(palette.paper)
        .foregroundStyle(palette.ink)
        .tint(palette.accent)
        .pickerHost(picker)
        .environment(\.morrowTextScale, session.textScale)
        .preferredColorScheme(session.appearance.colorScheme)
    }

    @ViewBuilder private var pane: some View {
        if session.allowedScreen(initial) != initial, let license = session.license {
            LicenseFlowView(screen: license.repairScreen, session: session, license: license)
        } else if let workspace = session.local {
            LocalSettingsView(screen: initial, session: session, workspace: workspace)
        } else {
            #if DEBUG
            SettingsPane(screen: initial, session: session)
            #else
            HeadingView(title: "Settings unavailable", subtitle: "Reopen Morrow to reload your local preferences.")
            #endif
        }
    }
}
