import SwiftUI
import MorrowCore

struct AttentionAppearanceSettingsView: View {
    @Bindable var workspace: AttentionWorkspace
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.morrowTextScale) private var scale

    var body: some View {
        let layout = scale > 1.15 ? AnyLayout(VStackLayout(spacing: 12)) : AnyLayout(HStackLayout(alignment: .top, spacing: 12))
        PreferenceGroup(title: "Menu bar & agenda") {
            layout {
                MorrowPicker("Menu bar", selection: $workspace.statusMode, options: AttentionStatusMode.allCases.map {
                    MorrowOption($0, $0.label)
                }, systemImage: "menubar.rectangle")
                .onChange(of: workspace.statusMode) { workspace.preferencesChanged() }
                .accessibilityIdentifier("attention.status-mode")
                MorrowPicker("Agenda size", selection: $workspace.agendaDensity, options: AttentionAgendaDensity.allCases.map {
                    MorrowOption($0, $0.label)
                }, systemImage: "text.alignleft")
                .onChange(of: workspace.agendaDensity) { workspace.preferencesChanged() }
                .accessibilityIdentifier("attention.agenda-density")
            }
            PreferenceCaption(text: "Calendar colors follow the source. Reduce Motion is \(reduceMotion ? "on" : "off") in macOS.")
        }
    }
}
