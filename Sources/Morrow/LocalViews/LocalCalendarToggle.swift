import SwiftUI
import MorrowCore

struct LocalCalendarToggle: View {
    let calendar: SourceCalendar
    let workspace: LocalWorkspace
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Toggle(isOn: selection) {
            HStack(spacing: 9) {
                Circle().fill(calendarColor).frame(width: 9, height: 9).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text(calendar.name).morrowFont(13, weight: .medium)
                    PreferenceCaption(text: calendar.sourceName + (calendar.allowsModifications ? " · Editable" : " · Read-only"))
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .toggleStyle(.checkbox)
        .accessibilityIdentifier("calendar.selected." + calendar.key)
    }

    private var selection: Binding<Bool> {
        Binding(get: { calendar.isSelected }, set: { selected in
            if selected != calendar.isSelected { workspace.setSelected(calendar, value: selected) }
        })
    }

    private var calendarColor: Color {
        let hex = calendar.colorHex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
        guard hex.count == 6, let rgb = Int(hex, radix: 16) else { return Palette(scheme).accent }
        return Color(red: Double(rgb >> 16) / 255, green: Double((rgb >> 8) & 255) / 255, blue: Double(rgb & 255) / 255)
    }
}
