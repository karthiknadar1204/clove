import SwiftUI

struct UpdatePreferences: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let palette = Palette(scheme)
        HeadingView(title: "Updates")
        PreferenceGroup(title: "Installed version") {
            HStack(spacing: 14) {
                Image(systemName: "circle.hexagongrid")
                    .morrowFont(32, weight: .medium)
                    .foregroundStyle(palette.onAccent)
                    .padding(12)
                    .background(palette.accent.gradient, in: .rect(cornerRadius: 15))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Morrow").morrowFont(17, weight: .semibold)
                    PreferenceCaption(text: version)
                }
            }
            Divider()
            #if DEBUG
            Label("Development build", systemImage: "hammer")
            PreferenceCaption(text: "This build has no automatic updater. Install a newer development build to update Morrow.")
            #else
            Label("Preview build", systemImage: "macbook")
            PreferenceCaption(text: "This preview uses test licenses. Download a newer version from Morrow’s website to update.")
            #endif
        }
    }

    private var version: String {
        let bundle = Bundle.main
        let number = bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
        let build = bundle.object(forInfoDictionaryKey: "CFBundleVersion") as? String
        guard let number, let build else { return "Version information unavailable" }
        return "Version \(number) · Build \(build)"
    }
}
