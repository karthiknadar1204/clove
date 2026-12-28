import SwiftUI
import UniformTypeIdentifiers
import MorrowCore

struct ProviderConnectionView: View {
    let screen: ScreenID
    let session: ShellSession
    @Bindable var workspace: ProviderWorkspace
    let inSettings: Bool
    #if DEBUG
    @State private var importing = false
    #endif

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if !inSettings {
                Button(backLabel, systemImage: "chevron.left", action: back)
                    .buttonStyle(MorrowButtonStyle(quiet: true))
                    .accessibilityIdentifier("provider.back")
            }
            switch screen {
            case .providerPicker:
                HeadingView(title: "Connect Google Calendar", subtitle: "All readable calendars start selected. Adjust your selection in Settings → Accounts. Disconnecting stops sync but keeps local copies.")
                if !workspace.configured {
                    #if DEBUG
                    PreferenceGroup(title: "Development setup") {
                        PreferenceCaption(text: "Import the Desktop OAuth client JSON from Morrow’s Google Cloud project. The client is stored in Keychain.")
                        Button("Import Desktop client JSON") { importing = true }
                            .buttonStyle(MorrowButtonStyle()).accessibilityIdentifier("provider.import")
                    }
                    #else
                    NoteView(text: ProviderError.configuration.message, warning: true)
                    #endif
                }
                PreferenceCaption(text: "Approve access in your browser. Credentials stay in Keychain. Meet links and event edits need separate permissions.")
                Button("Connect Google", systemImage: "arrow.up.right", action: connect)
                    .buttonStyle(MorrowButtonStyle(primary: true))
                    .disabled(!workspace.configured || workspace.busy || workspace.isAuthorizing)
                    .accessibilityIdentifier("provider.connect-google")
                Button("Manage connections") { session.request(.accounts) }.buttonStyle(MorrowButtonStyle())
                Button("Use Apple Calendar instead") { session.request(.permission) }.buttonStyle(MorrowButtonStyle(quiet: true))
            case .auth:
                HeadingView(title: workspace.isAuthorizing ? "Continue in your browser" : "Connect your account", subtitle: workspace.authorizationCapability.explanation)
                if workspace.isAuthorizing {
                    ProgressView("Waiting for Google…").accessibilityIdentifier("provider.waiting")
                }
                PreferenceCaption(text: "Choose your Google account within three minutes. Morrow requests existing permissions again to keep them available. Your license is separate.")
                Button(workspace.isAuthorizing ? "Cancel connection" : "Try again", action: retryOrCancel)
                    .buttonStyle(MorrowButtonStyle(primary: !workspace.isAuthorizing))
                    .accessibilityIdentifier("provider.auth-action")
            case .reconnect:
                if let connection = selected {
                    HeadingView(title: authorizationTitle, subtitle: connection.email)
                    NoteView(text: workspace.authorizationCapability.explanation)
                    PreferenceCaption(text: "Choose this same account in your browser. Saved links, drafts and cached calendars stay on this Mac.")
                    Button(workspace.authorizationCapability == .readCalendar ? "Reconnect Google" : "Continue with Google") {
                        session.request(.auth)
                        workspace.authorize(replacing: connection.id, capability: workspace.authorizationCapability)
                    }
                    .buttonStyle(MorrowButtonStyle(primary: true))
                    .disabled(workspace.isAuthorizing)
                    .accessibilityIdentifier("provider.reconnect-confirm")
                }
                if workspace.authorizationOrigin == .accounts {
                    Button("Back to connections") { session.request(.accounts) }.buttonStyle(MorrowButtonStyle())
                }
            case .disconnect:
                if let connection = selected {
                    HeadingView(title: "Disconnect Google?", subtitle: connection.email)
                    PreferenceCaption(text: "This removes credentials from this Mac. Google events, other sources, saved links, drafts and your last calendar copy stay intact.")
                    Button("Disconnect from this Mac") {
                        workspace.disconnect(connection.id, revoke: false) { session.request(.accounts) }
                    }
                    .buttonStyle(MorrowButtonStyle(primary: true))
                    .accessibilityIdentifier("provider.disconnect-local")
                    DisclosureGroup("Also remove Google’s permission") {
                        VStack(alignment: .leading, spacing: 10) {
                            PreferenceCaption(text: "Revoking access can remove all Morrow permissions for this Google account, including on other devices. Your calendar stays in Google.")
                            Button("Revoke at Google and disconnect") {
                                workspace.disconnect(connection.id, revoke: true) { session.request(.accounts) }
                            }
                            .buttonStyle(MorrowButtonStyle())
                            .accessibilityIdentifier("provider.revoke")
                        }.padding(.top, 8)
                    }.morrowFont(12)
                }
                Button("Keep connection") { session.request(.accounts) }.buttonStyle(MorrowButtonStyle(quiet: true))
            default:
                HeadingView(title: "Accounts", subtitle: "Manage Google Calendar and Meet permissions for each account.")
                if workspace.connections.isEmpty {
                    PreferenceGroup(title: "") {
                        Label("No Google accounts", systemImage: "person.crop.circle")
                        PreferenceCaption(text: "You can still use Apple Calendar and saved links.")
                    }
                }
                ForEach(workspace.connections) { connection in
                    GoogleAccountPreferences(connection: connection, workspace: workspace, session: session,
                                             origin: inSettings ? .settings : .accounts)
                }
                .disabled(workspace.isAuthorizing)
                Button("Add Google connection", systemImage: "plus") {
                    workspace.selectedID = nil
                    session.request(.providerPicker)
                }
                .buttonStyle(MorrowButtonStyle(primary: true))
                .disabled(workspace.isAuthorizing)
                .accessibilityIdentifier("provider.add")
                PreferenceCaption(text: "Google and Apple Calendar sync separately. Creating Meet links and editing owned calendars require additional permissions.")
            }
            if workspace.hasPendingCleanup {
                Button("Retry credential cleanup", action: workspace.retryCleanup).buttonStyle(MorrowButtonStyle())
                NoteView(text: "The connection is off. Unlock Keychain and retry to finish removing its credentials from this Mac.")
            }
            if let message = workspace.message { NoteView(text: message).accessibilityIdentifier("provider.message") }
        }
        .disabled(workspace.busy)
        #if DEBUG
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
            if case .success(let url) = result { Task { await workspace.importClient(from: url) } }
        }
        #endif
    }

    private var selected: ProviderConnection? { workspace.connections.first { $0.id == workspace.selectedID } }

    private var authorizationTitle: String {
        switch workspace.authorizationCapability {
        case .readCalendar: "Reconnect Google"
        case .editOwnedEvents: "Enable calendar editing"
        case .createMeet: "Enable Meet creation"
        }
    }

    private var backLabel: String {
        guard screen == .reconnect || screen == .auth else { return "Back to meetings" }
        return switch workspace.authorizationOrigin {
        case .schedule: "Back to draft"
        case .instant: "Back to meeting"
        case .settings: "Back to Accounts"
        case .accounts: "Back to meetings"
        }
    }

    private func back() {
        guard screen == .reconnect || screen == .auth else { session.request(.today); return }
        if workspace.isAuthorizing { workspace.cancel() }
        if workspace.authorizationOrigin == .accounts { session.request(.today) }
        else { session.returnFromGoogleAuthorization() }
    }

    private func connect() {
        guard workspace.prepareAuthorization(for: nil, capability: .readCalendar, from: .accounts) else { return }
        session.request(.auth)
        workspace.authorize()
    }

    private func retryOrCancel() {
        guard workspace.isAuthorizing else {
            workspace.authorize(replacing: workspace.selectedID, capability: workspace.authorizationCapability)
            return
        }
        workspace.cancel()
        session.returnFromGoogleAuthorization()
    }
}
