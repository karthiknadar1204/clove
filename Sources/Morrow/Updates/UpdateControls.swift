import Sparkle
import SwiftUI

struct UpdateControls: View {
    let updater: SPUUpdater
    let pendingVersion: String?
    @State private var canCheck = false
    @State private var lastCheck: Date?
    @State private var automaticChecks = false

    var body: some View {
        PreferenceSwitch(title: "Check automatically", isOn: $automaticChecks)
            .accessibilityIdentifier("updates.automatic")
            .onReceive(updater.publisher(for: \.automaticallyChecksForUpdates)) { automaticChecks = $0 }
            .onChange(of: automaticChecks) { _, enabled in
                if enabled != updater.automaticallyChecksForUpdates {
                    updater.automaticallyChecksForUpdates = enabled
                }
            }
        PreferenceCaption(text: "Background checks show a quiet indicator in Morrow. Nothing installs without your permission.")
        Divider()
        ViewThatFits(in: .horizontal) {
            HStack {
                status
                Spacer()
                checkButton
            }.fixedSize(horizontal: true, vertical: false).frame(maxWidth: .infinity, alignment: .leading)
            VStack(alignment: .leading, spacing: 8) { status; checkButton }
        }
        .onReceive(updater.publisher(for: \.canCheckForUpdates)) { canCheck = $0 }
        .onReceive(updater.publisher(for: \.lastUpdateCheckDate)) { lastCheck = $0 }
    }

    private var checkButton: some View {
        Button(pendingVersion == nil ? "Check for updates" : "Review update", systemImage: "arrow.triangle.2.circlepath") {
            updater.checkForUpdates()
        }
        .buttonStyle(MorrowButtonStyle())
        .disabled(!canCheck)
        .accessibilityIdentifier("updates.check")
    }

    @ViewBuilder private var status: some View {
        if let pendingVersion {
            Text("Version \(pendingVersion) available").morrowFont(12, weight: .medium)
        } else if let lastCheck {
            PreferenceCaption(text: "Last check · " + lastCheck.formatted(date: .abbreviated, time: .shortened))
        } else {
            PreferenceCaption(text: "No checks yet")
        }
    }
}
