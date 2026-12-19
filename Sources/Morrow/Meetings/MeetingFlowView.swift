import SwiftUI
import MorrowCore

struct MeetingFlowView: View {
    let screen: ScreenID
    let session: ShellSession
    @Bindable var meetings: MeetingWorkspace
    @Environment(\.colorScheme) private var scheme
    private var destinations: [MorrowOption<BrowserRoute>] {
        let routes = meetings.options.map { MorrowOption($0.route, $0.name) }
        if routes.contains(where: { $0.id == meetings.selectedRoute }) { return routes }
        return [MorrowOption(meetings.selectedRoute, "Saved destination unavailable")] + routes
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Button("Back to meetings", systemImage: "chevron.left") { session.request(.today) }.buttonStyle(MorrowButtonStyle(quiet: true)).accessibilityIdentifier("opening.back")
            if screen == .linkChoices {
                HeadingView(title: "Choose a link", subtitle: "Pick the link and browser to use for this event.")
                ForEach(meetings.choices, id: \.self) { link in
                    Button { meetings.choose(link) } label: {
                        HStack(alignment: .top, spacing: 10) {
                            Image(systemName: meetings.openingLink == link ? "checkmark.circle.fill" : "circle").foregroundStyle(Palette(scheme).accent)
                            VStack(alignment: .leading, spacing: 5) {
                                Text(meetings.label(for: link)).morrowFont(12, weight: .semibold)
                                Text(link.value).morrowFont(10.5).multilineTextAlignment(.leading)
                            }
                            Spacer(minLength: 0)
                        }.padding(12).frame(maxWidth: .infinity, alignment: .leading).background(Palette(scheme).soft, in: .rect(cornerRadius: 12))
                    }.buttonStyle(.plain).accessibilityLabel((link.isGoogleMeet ? "Google Meet: " : "Web link: ") + link.value).accessibilityIdentifier("choice." + link.value).accessibilityValue(meetings.openingLink == link ? "Selected" : "Not selected")
                }
                MorrowPicker("Open with", selection: $meetings.selectedRoute, options: destinations, systemImage: "globe")
                    .accessibilityIdentifier("choice.route")
                Button(meetings.openingLink?.openingLabel ?? "Open link", systemImage: "arrow.up.right") { meetings.openChoice() }.buttonStyle(MorrowButtonStyle(primary: true)).accessibilityIdentifier("choice.open")
            } else {
                Image(systemName: meetings.opened ? "arrow.up.right.circle.fill" : "video").morrowFont(30).foregroundStyle(Palette(scheme).accent).accessibilityHidden(true)
                HeadingView(title: meetings.isOpening ? "Opening your meeting…" : meetings.opened ? "Link opened" : "Couldn’t open the link", subtitle: meetings.routeName(meetings.openingRoute))
                if meetings.isOpening { ProgressView("Asking macOS to open the link…") }
                if let link = meetings.openingLink {
                    Text(link.value).morrowFont(11, design: .monospaced).textSelection(.enabled).padding(12).frame(maxWidth: .infinity, alignment: .leading).background(Palette(scheme).soft, in: .rect(cornerRadius: 12))
                    if let error = meetings.error { NoteView(text: error, warning: true).accessibilityIdentifier("opening.error") }
                    if meetings.opened { Text("Opened").morrowFont(12, weight: .semibold).accessibilityIdentifier("opening.result") }
                    if !meetings.isOpening {
                        HStack {
                            Button("Copy link", systemImage: "square.on.square") { session.local?.copy(link) }.buttonStyle(MorrowButtonStyle()).accessibilityIdentifier("opening.copy")
                            Button("Use default browser") { meetings.open(link, route: .systemDefault) }.buttonStyle(MorrowButtonStyle(primary: true)).accessibilityIdentifier("opening.fallback")
                        }
                    }
                } else if let error = meetings.error { NoteView(text: error, warning: true) }
                NoteView(text: "For Google Meet, check your account and join in the browser.")
                Button("Browser preferences") { session.request(.routing) }.buttonStyle(MorrowButtonStyle(quiet: true))
            }
        }.padding(.top, 5)
    }
}
