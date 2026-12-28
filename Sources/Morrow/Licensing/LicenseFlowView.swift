import SwiftUI
import MorrowCore

struct LicenseFlowView: View {
    let screen: ScreenID
    let session: ShellSession
    @Bindable var license: LicenseWorkspace
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Label("DODO SANDBOX · TEST MODE", systemImage: "testtube.2")
                .morrowFont(10, weight: .semibold).foregroundStyle(Palette(scheme).accent)
            switch screen {
            case .purchase:
                HeadingView(title: "A calmer day. Yours to keep.", subtitle: "One menu-bar home for your Google Meet calls, calendar, and saved links.")
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("$9").morrowFont(44, weight: .semibold)
                    Text("once · no expiry").foregroundStyle(Palette(scheme).muted)
                }
                DetailPair(label: "Your license", value: "Two active Macs")
                DetailPair(label: "Offline", value: "30 days after a successful check")
                NoteView(text: "This is a test checkout. It cannot charge real money. Google connections are optional. You do not need a Morrow account.")
                Button("Open $9 test checkout") { license.checkout() }.buttonStyle(MorrowButtonStyle(primary: true)).accessibilityIdentifier("license.buy")
                entryButton
                recoveryButton
                HStack(spacing: 18) {
                    Link("Privacy policy", destination: MorrowLinks.privacyPolicy)
                        .accessibilityIdentifier("license.privacy")
                    Link("Terms", destination: MorrowLinks.terms)
                        .accessibilityIdentifier("license.terms")
                    Link("Support", destination: MorrowLinks.support)
                        .accessibilityIdentifier("license.support")
                }
                .morrowFont(12)
                .frame(maxWidth: .infinity)
            case .checkoutPending:
                HeadingView(title: "Your key comes from Dodo.", subtitle: "Finish the test checkout in your browser, then enter the key from your Dodo receipt or customer portal.")
                NoteView(text: "Returning from checkout does not unlock the app. Morrow checks the key and this Mac’s activation directly with Dodo.")
                entryButton
                Button("I canceled checkout") { session.request(.checkoutCanceled) }.buttonStyle(MorrowButtonStyle())
                Button("Checkout failed") { session.request(.checkoutFailed) }.buttonStyle(MorrowButtonStyle(quiet: true))
            case .checkoutCanceled, .checkoutFailed:
                HeadingView(title: screen == .checkoutCanceled ? "No rush. Your data is here." : "Let’s try checkout again.", subtitle: "A payment page alone never activates Morrow.")
                Button("Open test checkout") { license.checkout() }.buttonStyle(MorrowButtonStyle(primary: true))
                entryButton
            case .licenseEntry:
                HeadingView(title: "One key. Your own little shortcut.", subtitle: "Paste the Dodo license key for Morrow. The first activation needs an internet connection.")
                LicenseKeyField(text: $license.input) { license.activate() }.frame(height: 35)
                Text("Stored only in this Mac’s Keychain. Never in your calendar database.").morrowFont(11).foregroundStyle(Palette(scheme).muted)
                Button("Activate this Mac") { license.activate() }.buttonStyle(MorrowButtonStyle(primary: true))
                    .disabled(license.input.isEmpty || license.busy).accessibilityIdentifier("license.activate")
                recoveryButton
            case .licenseActivating:
                ProgressView().controlSize(.small)
                HeadingView(title: "Making room for this Mac…", subtitle: "Checking your key with Dodo. You can close the popover; the operation will finish safely.")
            case .licenseActive, .offlineLicense:
                Image(systemName: screen == .offlineLicense ? "wifi.slash" : "checkmark.seal.fill").morrowFont(30).foregroundStyle(Palette(scheme).accent).accessibilityHidden(true)
                HeadingView(title: screen == .offlineLicense ? "A little room to work offline." : "Morrow is yours.", subtitle: "Your license has no expiration. Two active Macs are included.")
                licenseDetails
                if screen == .offlineLicense { NoteView(text: "Offline access has a fixed deadline. Failed checks never extend it.") }
                Button("Open meetings") { session.request(session.hasCompletedOnboarding ? .today : .welcome) }.buttonStyle(MorrowButtonStyle(primary: true)).accessibilityIdentifier("license.continue")
                Button("License settings") { session.request(.licenseSettings) }.buttonStyle(MorrowButtonStyle())
            case .licenseSettings:
                HeadingView(title: "Your key. Your Macs.", subtitle: "$9 once · no expiry · two active Macs. This build uses Dodo Test Mode only.")
                licenseDetails
                Button("Verify license now") { license.check() }.buttonStyle(MorrowButtonStyle()).accessibilityIdentifier("license.verify")
                if license.snapshot.hasActivation {
                    Button("Deactivate this Mac…") { session.request(.licenseDeactivate) }.buttonStyle(MorrowButtonStyle()).accessibilityIdentifier("license.deactivate-request")
                }
                entryButton
                recoveryButton
            case .licenseDeactivate:
                HeadingView(title: "Make room for another Mac?", subtitle: "Deactivate only this installation. Your calendars, provider connections, saved links, and drafts stay on this Mac.")
                NoteView(text: "The slot is freed only when Dodo confirms. An interrupted result stays recoverable.")
                Button("Deactivate this Mac") { license.deactivate() }.buttonStyle(MorrowButtonStyle(primary: true)).accessibilityIdentifier("license.deactivate-confirm")
                Button("Keep this Mac activated") { session.request(.licenseSettings) }.buttonStyle(MorrowButtonStyle())
            case .restoreLicense:
                HeadingView(title: "Find your way back.", subtitle: "Look for your Dodo purchase email and customer portal link. Keep your receipt or purchase reference for support.")
                NoteView(text: "For a lost Mac, removed Keychain data, or an interrupted activation, the merchant must check Dodo’s purchase and activation records before freeing a slot. Reinstalling does not reset the two-Mac limit.")
                if license.snapshot.status == .activationUnknown || license.snapshot.status == .deactivationUnknown {
                    Toggle("The merchant confirmed recovery in Dodo", isOn: $license.recoveryConfirmed).morrowFont(12)
                    Button("Clear recovered attempt") { license.finishRecovery() }.buttonStyle(MorrowButtonStyle()).disabled(!license.recoveryConfirmed)
                } else { entryButton }
            default:
                if license.snapshot.status == .wrongProduct && license.snapshot.hasActivation {
                    HeadingView(title: "Switch test licenses", subtitle: "This Mac has a key from another product. Deactivate it here, then enter your Morrow key from Meetpaw. Your calendar connections and local data stay on this Mac.")
                    Button("Deactivate this Mac…") { session.request(.licenseDeactivate) }
                        .buttonStyle(MorrowButtonStyle(primary: true))
                        .accessibilityIdentifier("license.deactivate-request")
                    recoveryButton
                } else {
                    licenseError
                }
            }
            if let message = license.message { NoteView(text: message, warning: true) }
            if license.busy, screen != .licenseActivating { ProgressView("Checking with Dodo…").controlSize(.small) }
        }
        .disabled(license.busy && screen != .licenseActivating)
    }
    @ViewBuilder
    private var licenseError: some View {
        HeadingView(title: errorTitle, subtitle: license.snapshot.failure?.message ?? "Verify your Dodo key to continue. Your local app data stays on this Mac.")
        if license.snapshot.hasActivation || license.snapshot.status == .storageUnavailable {
            Button("Check again online") { license.check() }.buttonStyle(MorrowButtonStyle(primary: true)).accessibilityIdentifier("license.retry")
        }
        if license.snapshot.status != .activationUnknown && license.snapshot.status != .deactivationUnknown { entryButton }
        recoveryButton
        if license.snapshot.hasActivation, license.snapshot.status != .deactivationUnknown {
            Button("Deactivate this Mac…") { session.request(.licenseDeactivate) }.buttonStyle(MorrowButtonStyle())
        }
    }
    private var entryButton: some View {
        Button("Enter license key") { session.request(.licenseEntry) }.buttonStyle(MorrowButtonStyle()).accessibilityIdentifier("license.enter")
    }
    private var recoveryButton: some View {
        Button("Help recovering a key") { session.request(.restoreLicense) }.buttonStyle(MorrowButtonStyle(quiet: true)).accessibilityIdentifier("license.recover")
    }
    private var licenseDetails: some View {
        VStack(alignment: .leading, spacing: 10) {
            DetailPair(label: "Key", value: license.snapshot.maskedKey ?? "No key on this Mac")
            DetailPair(label: "Last verified", value: license.snapshot.lastValidatedAt?.formatted(date: .abbreviated, time: .shortened) ?? "Not yet verified")
            if let deadline = license.snapshot.offlineUntil { DetailPair(label: "Offline until", value: deadline.formatted(date: .abbreviated, time: .shortened)) }
        }
    }
    private var errorTitle: String {
        switch license.snapshot.status {
        case .deviceLimit: "Two Macs, already at home."
        case .invalid: "This key needs attention."
        case .wrongProduct: "A different key is needed."
        case .activationUnknown: "Let’s recover this activation."
        case .deactivationUnknown: "Waiting for a clear answer."
        case .storageUnavailable: "Secure storage needs attention."
        default: "A quick online check."
        }
    }
}
