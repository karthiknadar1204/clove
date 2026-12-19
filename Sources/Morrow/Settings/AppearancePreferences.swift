import SwiftUI

struct AppearancePreferences: View {
    @Bindable var session: ShellSession
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HeadingView(title: "Appearance")
        PreferenceGroup(title: "Theme") {
            HStack(alignment: .top, spacing: 10) {
                ForEach(AppAppearance.allCases) { appearance in
                    ThemeOption(option: appearance, selection: $session.appearance)
                }
            }
            Divider()
            HStack(spacing: 10) {
                Text("Text size").morrowFont(13, weight: .medium)
                Slider(value: $session.textScale, in: 1...1.8, step: 0.05)
                    .accessibilityLabel("Text size")
                    .accessibilityValue(session.textScale.formatted(.percent.precision(.fractionLength(0))))
                Text(session.textScale, format: .percent.precision(.fractionLength(0)))
                    .morrowFont(12, weight: .semibold)
                    .monospacedDigit()
                    .foregroundStyle(Palette(scheme).accent)
            }
        }
        if let attention = session.attention {
            AttentionAppearanceSettingsView(workspace: attention)
        }
        PreferenceGroup(title: "Privacy") {
            Toggle("Keep event titles private", isOn: $session.privateTitles)
                .toggleStyle(.checkbox)
                .accessibilityIdentifier("settings.private-titles")
            PreferenceCaption(text: "Hide titles in compact lists, the menu bar and alerts. Open meeting details to see the full title.")
        }
    }
}
