import SwiftUI

struct UpdatePreferences: View {
    let session: ShellSession
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let palette = Palette(scheme)
        let updates = session.updates
        HeadingView(title: "Updates")
        PreferenceGroup(title: "") {
            HStack(spacing: 12) {
                Image(systemName: "circle.hexagongrid")
                    .morrowFont(26, weight: .semibold)
                    .foregroundStyle(palette.onAccent)
                    .frame(width: 46, height: 46)
                    .background(palette.accent.gradient, in: .rect(cornerRadius: 12))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Morrow").morrowFont(16, weight: .semibold)
                    PreferenceCaption(text: version)
                }
                Spacer()
                Text("Private preview")
                    .morrowFont(11, weight: .semibold)
                    .foregroundStyle(palette.accent)
                    .padding(.horizontal, 9).padding(.vertical, 5)
                    .background(palette.tint, in: .capsule)
            }
            Divider()
            if let updater = updates.updater {
                UpdateControls(updater: updater, pendingVersion: updates.pendingVersion, recoveryMessage: updates.recoveryMessage)
            } else if let reason = updates.unavailableReason {
                Label(reason, systemImage: "pause.circle")
                    .morrowFont(12)
                    .foregroundStyle(palette.muted)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("updates.unavailable")
            }
        }
        PreferenceGroup(title: "Release notes") {
            Text("Signed updates").morrowFont(13, weight: .semibold)
            PreferenceCaption(text: "Morrow verifies updates before opening them. When an update is available, you decide when to install it and restart.")
        }
    }

    private var version: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "—"
        let build = info?["CFBundleVersion"] as? String ?? "—"
        return "Version \(version) (\(build))"
    }
}
