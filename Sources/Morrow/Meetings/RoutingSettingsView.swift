import SwiftUI
import MorrowCore

struct RoutingSettingsView: View {
    let screen: ScreenID
    @Bindable var meetings: MeetingWorkspace

    var body: some View {
        if screen == .routing {
            HeadingView(title: "Destinations", subtitle: "Choose where Morrow opens Google Meet links by default.")
            PreferenceGroup(title: "Browser") {
                MorrowPicker("Default destination", selection: $meetings.preferences.defaultRoute,
                             options: destinations, systemImage: "safari")
                    .accessibilityIdentifier("routing.default")
                Button("Save destination", action: meetings.savePreferences)
                    .buttonStyle(MorrowButtonStyle(primary: true)).accessibilityIdentifier("routing.save")
            }
            PreferenceGroup(title: "Browser profiles") {
                PreferenceCaption(text: "Load browsers and Chrome profile names stored on this Mac. Safari uses its current session. Check the Google account in your browser before joining.")
                Button("Load browsers and Chrome profiles", systemImage: "arrow.clockwise") {
                    meetings.refreshOptions(includeProfiles: true)
                }.buttonStyle(MorrowButtonStyle())
                Divider()
                Label("Unavailable destination", systemImage: "safari")
                PreferenceCaption(text: "If a browser or profile disappears, Morrow asks before opening the link in your default browser.")
            }
        } else {
            HeadingView(title: "Link rules", subtitle: "Label Google Meet calls and open them in a specific browser or profile.")
            PreferenceGroup(title: "New rule") {
                FormField(title: "Label", text: $meetings.ruleLabel, identifier: "rule.label", placeholder: "Team meetings")
                FormField(title: "Meet path", text: $meetings.rulePath, identifier: "rule.path", placeholder: "/abc-defg-hij")
                PreferenceCaption(text: "Use / for every call or /abc-defg-hij for one meeting. A new rule replaces any rule with the same path.")
                MorrowPicker("Destination", selection: $meetings.ruleRoute,
                             options: meetings.options.map { MorrowOption($0.route, $0.name) }, systemImage: "safari")
                Button("Save Meet rule", action: meetings.addRule)
                    .buttonStyle(MorrowButtonStyle(primary: true)).accessibilityIdentifier("rule.save")
            }
            if let first = meetings.preferences.rules.first {
                PreferenceGroup(title: "Saved rules") {
                    ForEach(meetings.preferences.rules) { rule in
                        if rule.id != first.id { Divider() }
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(rule.label).morrowFont(13, weight: .semibold)
                                PreferenceCaption(text: rule.pathPrefix + " · " + meetings.routeName(rule.route))
                            }
                            Spacer()
                            Button("Remove rule") { meetings.removeRule(rule.id) }
                                .buttonStyle(MorrowButtonStyle()).accessibilityIdentifier("rule.remove." + rule.id)
                        }
                    }
                }
            }
            PreferenceCaption(text: "Only HTTPS meeting codes on meet.google.com can use Join. Ordinary HTTPS bookmarks open as links.")
        }
        if let error = meetings.error {
            NoteView(text: error, warning: true).accessibilityIdentifier("routing.error")
        }
    }

    private var destinations: [MorrowOption<BrowserRoute>] {
        let saved = meetings.preferences.defaultRoute
        var options = meetings.options.map { MorrowOption($0.route, $0.name) }
        if !meetings.options.contains(where: { $0.route == saved }) {
            options.insert(MorrowOption(saved, "Saved destination unavailable"), at: 0)
        }
        return options
    }
}
