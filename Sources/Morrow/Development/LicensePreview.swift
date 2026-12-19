#if DEBUG
import SwiftUI
import MorrowCore

struct LicensePreview: View {
    let screen: ScreenID
    @Bindable var session: ShellSession

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("PROPOSED LICENSE DESIGN · REVIEW NEEDED").font(.caption).foregroundStyle(.secondary)
            HeadingView(title: title, subtitle: subtitle)
            switch screen {
            case .purchase:
                Text("$9 once").morrowFont(34, weight: .semibold)
                NoteView(text: "Pay through Dodo, receive your key by email, and activate it here. No Morrow account is needed.")
                Button("Buy Morrow") { session.unavailable("Dodo checkout", phase: 5) }.buttonStyle(MorrowButtonStyle(primary: true))
                Button("Enter license key") { session.request(.licenseEntry) }.buttonStyle(MorrowButtonStyle())
            case .licenseEntry, .licenseInvalid, .licenseActivating:
                SecureField("License key", text: $session.licenseInput).textFieldStyle(.roundedBorder).accessibilityIdentifier("license.entry")
                if screen == .licenseInvalid { NoteView(text: "Example invalid-key response. Check the pasted key and its product.", warning: true) }
                if screen == .licenseActivating { ProgressView("Activation layout preview") }
                Button(screen == .licenseActivating ? "Activating…" : "Activate this Mac") { session.unavailable("Dodo key activation", phase: 5) }
                    .buttonStyle(MorrowButtonStyle(primary: true)).disabled(screen == .licenseActivating)
                Button("Help finding my key") { session.request(.restoreLicense) }.buttonStyle(MorrowButtonStyle(quiet: true))
            case .checkoutPending:
                ProgressView("Waiting for the emailed key · sample state")
                NoteView(text: "A checkout return page does not unlock the app. Enter the Dodo-issued key when it arrives.")
                Button("Enter my key") { session.request(.licenseEntry) }.buttonStyle(MorrowButtonStyle(primary: true))
            case .checkoutCanceled, .checkoutFailed:
                NoteView(text: "Return to purchase or enter a key you already own. No payment was attempted in this preview.", warning: screen == .checkoutFailed)
                Button("Back to purchase") { session.request(.purchase) }.buttonStyle(MorrowButtonStyle(primary: true))
            case .restoreLicense:
                NoteView(text: "Re-enter the original key. For a lost key or inaccessible Mac, support checks the Dodo purchase record.")
                Button("Enter original key") { session.request(.licenseEntry) }.buttonStyle(MorrowButtonStyle(primary: true))
                Button("Contact support") { session.unavailable("License recovery support", phase: 5) }.buttonStyle(MorrowButtonStyle())
            case .deviceLimit, .licenseDeactivate:
                NoteView(text: screen == .deviceLimit ? "The key has reached its configured activation limit. The number of allowed Macs is still undecided." : "Deactivate only this installation. Keep the activation reference until the result is confirmed.", warning: true)
                Button("Deactivate this Mac") { session.unavailable("Dodo activation deactivation", phase: 5) }.buttonStyle(MorrowButtonStyle(primary: true))
                Button("Help with a lost Mac") { session.request(.restoreLicense) }.buttonStyle(MorrowButtonStyle())
            case .offlineLicense, .licenseRecheckRequired:
                NoteView(text: screen == .offlineLicense ? "Example cached-validation state. The offline grace period is still a policy proposal." : "Reconnect to verify access. An absent, stale, or untrusted cache cannot grant first activation.", warning: true)
                Button("Check again") { session.unavailable("Online license validation", phase: 5) }.buttonStyle(MorrowButtonStyle(primary: true))
            case .licenseRevoked:
                NoteView(text: "Example revoked-key state. An explicit invalid result cannot use offline grace.", warning: true)
                Button("Get help") { session.request(.restoreLicense) }.buttonStyle(MorrowButtonStyle(primary: true))
            default:
                DetailPair(label: "License", value: "Example activated state · not a real key")
                DetailPair(label: "This Mac", value: "Sample installation")
                NoteView(text: "No license has been activated or validated in Phase 01. Device limits, duration, trial, and included updates remain undecided.")
                Button("Deactivate this Mac") { session.request(.licenseDeactivate) }.buttonStyle(MorrowButtonStyle())
            }
        }.padding(.top, 8)
    }
    private var title: String {
        switch screen {
        case .purchase: "A calmer day, one key away."
        case .checkoutPending: "Your key is on its way."
        case .checkoutCanceled: "Whenever you’re ready."
        case .checkoutFailed: "Checkout needs another try."
        case .licenseEntry: "Make this Mac yours."
        case .licenseActivating: "Checking your key…"
        case .licenseInvalid: "That key needs a second look."
        case .licenseActive: "You’re all set."
        case .restoreLicense: "Welcome back."
        case .deviceLimit: "This key is already in use."
        case .licenseDeactivate: "Deactivate this Mac?"
        case .offlineLicense: "A little room to stay offline."
        case .licenseRecheckRequired: "Let’s verify your key online."
        case .licenseRevoked: "This key is no longer active."
        default: "Your license"
        }
    }
    private var subtitle: String { "Dodo-managed license keys. No app login." }
}
#endif
