#if DEBUG
import SwiftUI
import MorrowCore

struct SettingsPane: View {
    let screen: ScreenID
    @Bindable var session: ShellSession
    @State private var first = true
    @State private var second = false
    @State private var third = false
    @State private var route = "Use system default"
    @State private var host = "meet.example.com"

    var body: some View {
        VStack(alignment: .leading, spacing: 17) {
            HeadingView(title: ScreenCatalog.entries.first { $0.id == screen }?.title ?? "Settings")
            switch screen {
            case .appearance:
                Picker("Appearance", selection: $session.appearance) {
                    ForEach(AppAppearance.allCases) { Text($0.rawValue).tag($0) }
                }.pickerStyle(.segmented).accessibilityIdentifier("settings.appearance")
                Toggle("Hide titles in the preview", isOn: $session.privateTitles)
                Text("Text size").font(.headline)
                Slider(value: $session.textScale, in: 1...1.35).accessibilityLabel("Preview text scale")
                NoteView(text: "Appearance applies to the native shell now. Complete title privacy across real notifications belongs to its later implementation phase.")
            case .general:
                DetailPair(label: "Primary click", value: "Open your agenda")
                DetailPair(label: "App form", value: "Native menu-bar popover")
                Toggle("Launch at login", isOn: $second).disabled(true).help("Available when native preferences are implemented")
                Button("Appearance and text size") { session.request(.appearance) }.buttonStyle(MorrowButtonStyle())
                Button("License settings") { session.request(.licenseSettings) }.buttonStyle(MorrowButtonStyle())
            case .accounts:
                ForEach(ProviderKind.allCases) { provider in
                    HStack {
                        Label(provider.rawValue, systemImage: "person.crop.circle")
                        Spacer()
                        Button("Connect") { session.provider = provider; session.request(.providerPicker) }.buttonStyle(MorrowButtonStyle())
                    }
                    Text("Sample account · not connected in this build").font(.caption).foregroundStyle(.secondary)
                    Divider()
                }
                NoteView(text: "Calendar-reading sources and conference-hosting accounts have separate capabilities.")
            case .reconnect, .disconnect:
                HeadingView(title: screen == .reconnect ? "Reconnect your Work account." : "Disconnect Google Work?", subtitle: "Sample account")
                NoteView(text: screen == .reconnect ? "Keep the source identity, saved settings, and draft while authorization is repaired." : "Removing a local connection leaves remote events intact. Upstream revocation is a separate action.")
                Button(screen == .reconnect ? "Reconnect in browser" : "Disconnect source") { session.unavailable("Changing a provider connection", phase: 3) }.buttonStyle(MorrowButtonStyle(primary: true))
                Button("Keep connection") { session.request(.accounts) }.buttonStyle(MorrowButtonStyle())
            case .calendarSettings:
                Toggle("Work · Google · Read and write", isOn: $first)
                Toggle("Personal · iCloud", isOn: $second)
                Toggle("Birthdays · Read-only · All-day", isOn: $third)
                NoteView(text: "Preview selections only. Real source identity, duplicates, visibility, and next-meeting filters are implemented with calendar data.")
            case .routing:
                Picker("Open meetings with", selection: $route) {
                    ForEach(["Use system default", "Safari", "Chrome · Work profile", "Native meeting app"], id: \.self) { Text($0) }
                }
                NoteView(text: "Safari follows its current session. A native app may ask for an account. Only destinations proven to work will be offered in the shipping app.")
            case .linkRules:
                FormField(title: "Allowed HTTPS host", text: $host)
                DetailPair(label: "Path", value: "/meeting/*")
                DetailPair(label: "Label", value: "Join meeting")
                NoteView(text: "Rules match safe HTTPS hosts and paths. Script schemes are never meeting destinations.")
                Button("Save rule") { session.unavailable("Custom link rules", phase: 4) }.buttonStyle(MorrowButtonStyle(primary: true))
            case .shortcuts, .shortcutConflict:
                DetailPair(label: "Meetings", value: "⌘ 1 · While this app is active")
                DetailPair(label: "Calendar", value: "⌘ 2 · While this app is active")
                DetailPair(label: "Saved links", value: "⌘ 3 · While this app is active")
                if screen == .shortcutConflict { NoteView(text: "Example conflict: that shortcut is already in use. Keep the previous working shortcut.", warning: true) }
                Button("Record global shortcut") { session.unavailable("Configurable global shortcuts", phase: 4) }.buttonStyle(MorrowButtonStyle())
            case .notifications:
                Toggle("Show system reminders", isOn: $first)
                Toggle("Use a full-screen alert", isOn: $second)
                Toggle("Open meetings automatically", isOn: $third)
                NoteView(text: "Example preferences. No notification permission, schedule, sound, or automatic opening is activated in this build.")
                Button("Preview automatic opening consent") { session.request(.autoOpen) }.buttonStyle(MorrowButtonStyle())
            case .privacy:
                DetailPair(label: "Local data", value: "SQLite for calendar snapshots, saved rooms, and drafts.")
                DetailPair(label: "Credentials", value: "Provider tokens and license activation belong in Keychain.")
                DetailPair(label: "Providers", value: "Connected services receive the requests required for their features.")
                NoteView(text: "This build makes no provider or license requests. It has no app login or cloud profile database.")
            case .diagnostics:
                DetailPair(label: "Google", value: "Not connected · sample source")
                DetailPair(label: "Zoom", value: "Not connected · sample source")
                DetailPair(label: "Last result", value: "No provider request performed")
                NoteView(text: "Reports must exclude event titles, guests, tokens, license keys, and meeting URLs by default.")
                Button("Copy redacted diagnostics") { session.unavailable("Diagnostic export", phase: 9) }.buttonStyle(MorrowButtonStyle())
            case .update:
                HeadingView(title: "A little better with every update.", subtitle: "Version 0.1 · native shell development build")
                NoteView(text: "Release updates must be signed and verified. No updater or public release feed is active.")
                Button("Check for updates") { session.unavailable("Signed updates", phase: 11) }.buttonStyle(MorrowButtonStyle())
            case .reminders:
                Toggle("Send the prototype to Nora · Work", isOn: $first)
                Toggle("Review launch copy · Personal", isOn: $second)
                Toggle("Write meeting notes · Completed", isOn: $third)
                Button("Add reminder") { session.request(.newReminder) }.buttonStyle(MorrowButtonStyle(primary: true))
                Button("Permission setup") { session.request(.reminderPermission) }.buttonStyle(MorrowButtonStyle(quiet: true))
                NoteView(text: "Sample reminders only. No EventKit Reminders have been read.")
            case .hiddenEvents:
                DetailPair(label: "Hidden", value: "Daily standup · Today · 09:00 · Sample event")
                Button("Restore this occurrence") { session.unavailable("Restoring a locally hidden event", phase: 4) }.buttonStyle(MorrowButtonStyle(primary: true))
                NoteView(text: "Hiding affects this agenda, not the remote event or its invitations.")
            default:
                NoteView(text: "This settings panel is a development preview.")
            }
        }.padding(.top, 8)
    }
}
#endif
