import SwiftUI
import MorrowCore

struct ComposerDateField: View {
    let title: String
    @Binding var selection: Date
    let includesTime: Bool
    let identifier: String

    @Environment(\.timeZone) private var zone
    @Environment(\.colorScheme) private var scheme
    @Environment(\.morrowTextScale) private var scale
    @Environment(PickerPresentation.self) private var presentation
    @State private var id = UUID()
    @FocusState private var focused: Bool
    private var expanded: Bool { presentation.active == id }
    private var palette: Palette { Palette(scheme) }
    private var day: LocalDay { LocalDay(containing: selection, in: zone) }

    var body: some View {
        let layout = includesTime && scale > 1.3
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
            : AnyLayout(HStackLayout(spacing: 8))
        layout {
            dateControl
            if includesTime {
                DatePicker(title + " time", selection: $selection, displayedComponents: .hourAndMinute)
                    .labelsHidden()
                    .datePickerStyle(.field)
                    .fixedSize()
                    .accessibilityIdentifier(identifier + ".time")
            }
        }
    }

    private var dateControl: some View {
        HStack(spacing: 4) {
            Button { presentation.active = id } label: {
                HStack(spacing: 9) {
                    Image(systemName: "calendar").foregroundStyle(palette.accent)
                    Text(displayedDate).morrowFont(13, weight: .medium)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, minHeight: 24, alignment: .leading)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .focused($focused)
            .accessibilityLabel(title)
            .accessibilityValue(displayedDate)
            .accessibilityHint("Choose a day")
            .accessibilityIdentifier(identifier)
            Divider().frame(height: 16)
            stepButton(-1, label: "Previous day", symbol: "chevron.left", suffix: ".previous-day")
            stepButton(1, label: "Next day", symbol: "chevron.right", suffix: ".next-day")
        }
        .morrowField()
        .overlay {
            if expanded { RoundedRectangle(cornerRadius: 9).strokeBorder(palette.accent, lineWidth: 1.5) }
        }
        .anchorPreference(key: PickerAnchor.self, value: .bounds) { bounds in
            guard expanded else { return nil }
            let calendar = MorrowDayPicker.Selection(identifier: identifier, title: title, day: day,
                                                      today: LocalDay(containing: .now, in: zone)) { chosen in
                presentation.dismiss()
                select(chosen)
            }
            return PickerAnchor(bounds: bounds, calendar: calendar)
        }
        .onChange(of: expanded) { if !expanded { focused = true } }
        .onDisappear { if expanded { presentation.dismiss() } }
    }

    private func stepButton(_ offset: Int, label: String, symbol: String, suffix: String) -> some View {
        Button {
            if let next = day.adding(days: offset) { select(next) }
        } label: {
            Label(label, systemImage: symbol)
                .labelStyle(.iconOnly)
                .morrowFont(11, weight: .semibold)
                .frame(width: 24, height: 24)
                .contentShape(.rect)
        }
        .buttonStyle(.borderless)
        .help(label)
        .accessibilityIdentifier(identifier + suffix)
    }

    private func select(_ chosen: LocalDay) {
        guard chosen != day, let date = chosen.date(in: zone) else { return }
        guard includesTime else { selection = date; return }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let time = calendar.dateComponents([.hour, .minute, .second], from: selection)
        if let value = calendar.date(bySettingHour: time.hour ?? 0, minute: time.minute ?? 0, second: time.second ?? 0,
                                     of: date, matchingPolicy: .nextTimePreservingSmallerComponents) {
            selection = value
        }
    }

    private var displayedDate: String {
        var style = Date.FormatStyle(date: .abbreviated, time: .omitted).weekday(.abbreviated)
        style.timeZone = zone
        style.calendar = Calendar(identifier: .gregorian)
        return selection.formatted(style)
    }
}
