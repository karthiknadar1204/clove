import SwiftUI
import MorrowCore

struct LicensePreferences: View {
    let session: ShellSession
    let license: LicenseWorkspace
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let palette = Palette(scheme)
        HeadingView(title: "License")
        VStack(alignment: .leading, spacing: 8) {
            Label("Dodo sandbox · Test mode", systemImage: "testtube.2")
                .morrowFont(12, weight: .semibold).foregroundStyle(palette.accent)
            Text("$9 once · Two active Macs").morrowFont(18, weight: .semibold)
            PreferenceCaption(text: "No expiry. Each successful check allows up to 30 days of offline use.")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(palette.tint, in: .rect(cornerRadius: 13))
        .overlay { RoundedRectangle(cornerRadius: 13).strokeBorder(palette.tintLine) }
        PreferenceGroup(title: "This Mac") {
            LabeledContent("Status", value: status)
            Divider()
            LabeledContent("Key", value: license.snapshot.maskedKey ?? "No key on this Mac")
            Divider()
            LabeledContent("Last verified", value: license.snapshot.lastValidatedAt?.formatted(date: .abbreviated, time: .shortened) ?? "Not yet verified")
            if let deadline = license.snapshot.offlineUntil {
                Divider()
                LabeledContent("Offline until", value: deadline.formatted(date: .abbreviated, time: .shortened))
            }
            Divider()
            PreferenceActions {
                Button("Enter license key") { session.request(.licenseEntry) }
                    .accessibilityIdentifier("license.enter")
                Button("Verify license now", action: license.check)
                    .accessibilityIdentifier("license.verify")
                if license.snapshot.hasActivation {
                    Button("Deactivate this Mac…") { session.request(.licenseDeactivate) }
                        .accessibilityIdentifier("license.deactivate-request")
                }
            }.buttonStyle(MorrowButtonStyle())
        }.disabled(license.busy)
        if license.busy { ProgressView("Checking with Dodo…").controlSize(.small) }
        if let message = license.message ?? license.snapshot.failure?.message {
            NoteView(text: message, warning: true)
        }
        Button("Help recovering a key", systemImage: "questionmark.circle") { session.request(.restoreLicense) }
            .buttonStyle(.link)
            .disabled(license.busy)
            .accessibilityIdentifier("license.recover")
    }

    private var status: String {
        if license.unlockedFixture { return "Development preview" }
        switch license.snapshot.status {
        case .active: return license.canUseApp ? "Active" : "Check required"
        case .unlicensed: return "No license"
        case .offline: return license.canUseApp ? "Offline" : "Check required"
        case .recheck: return "Check required"
        case .invalid: return "Invalid key"
        case .wrongProduct: return "Wrong product"
        case .deviceLimit: return "Device limit reached"
        case .activationUnknown: return "Activation unconfirmed"
        case .deactivationUnknown: return "Deactivation unconfirmed"
        case .storageUnavailable: return "Keychain unavailable"
        }
    }
}
