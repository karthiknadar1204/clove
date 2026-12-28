import SwiftUI
import MorrowCore

@MainActor
enum SchedulingTimeZones {
    private static let known = Set(TimeZone.knownTimeZoneIdentifiers).union(["UTC"])
    private static let choices = known.sorted().map { option($0) }

    static func options(including identifiers: [String]) -> [MorrowOption<String>] {
        let extra = identifiers.filter { !known.contains($0) && TimeZone(identifier: $0) != nil }
        return extra.isEmpty ? choices : extra.map { option($0) } + choices
    }

    private static func option(_ id: String) -> MorrowOption<String> {
        MorrowOption(id, id.replacingOccurrences(of: "_", with: " "))
    }
}

struct SchedulingTimeZonesView: View {
    let session: ShellSession
    @Bindable var workspace: SchedulingWorkspace

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ComposerHeading(title: "Compare time zones", backLabel: "Back to draft", back: returnToForm)
            VStack(alignment: .leading, spacing: 4) {
                Text("Event date").morrowFont(11, weight: .medium).foregroundStyle(Palette(scheme).muted)
                ComposerDateField(title: "Event date", selection: $workspace.date, includesTime: false,
                                  identifier: "schedule.compare-date")
                    .environment(\.timeZone, TimeZone(identifier: workspace.timeZoneID) ?? .gmt)
            }
            if workspace.allDay {
                NoteView(text: "All-day events use calendar dates. Turn off All day in the draft to compare start times.")
            } else {
                ComposerTimeField(title: "Start in " + workspace.timeZoneID + " (24-hour)", text: $workspace.clock,
                                  identifier: "schedule.compare-time")
                let zones = workspace.comparisonZoneIDs
                MorrowMultiPicker(title: "Time zones", selection: $workspace.comparisonZoneIDs,
                                  options: SchedulingTimeZones.options(including: zones).filter { $0.id != workspace.timeZoneID },
                                  systemImage: "globe", summary: summary(zones))
                    .accessibilityIdentifier("schedule.compare-list")
                preview
            }
            Button(workspace.allDay ? "Return to draft" : "Use this time", action: returnToForm)
                .buttonStyle(MorrowButtonStyle(primary: true))
                .disabled(!workspace.allDay && ClockTime(workspace.clock) == nil)
                .accessibilityIdentifier("schedule.use-zone-time")
        }
    }

    private func summary(_ zones: [String]) -> String {
        guard !zones.isEmpty else { return "Choose time zones" }
        let names = zones.prefix(2).map { id in
            String(id.split(separator: "/").last ?? Substring(id)).replacingOccurrences(of: "_", with: " ")
        }
        return names.joined(separator: ", ") + (zones.count > 2 ? "  +\(zones.count - 2)" : "")
    }

    private func returnToForm() {
        session.request(workspace.isEditing ? .editing : .schedule)
    }

    @ViewBuilder private var preview: some View {
        if let instant = previewStart {
            ComposerGroup {
                ForEach([workspace.timeZoneID] + workspace.comparisonZoneIDs, id: \.self) { zone in
                    if zone != workspace.timeZoneID { Divider() }
                    zoneRow(zone, instant: instant)
                }
            }
        } else if ClockTime(workspace.clock) != nil {
            NoteView(text: "Enter a valid 24-hour time. If the clocks change at this time, choose the occurrence in the draft.", warning: true)
        }
        Text("Local times include daylight saving on the event date. Morrow doesn’t check guest availability.")
            .morrowFont(11).foregroundStyle(Palette(scheme).muted)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func zoneRow(_ zone: String, instant: Date) -> some View {
        let palette = Palette(scheme)
        let name = zone.replacingOccurrences(of: "_", with: " ")
        let time = SchedulingView.dateText(instant, zone: zone)
        let difference = offset(instant, zone: zone)
        return HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                Text(name).morrowFont(11, weight: .medium).foregroundStyle(palette.muted)
                Text(time).morrowFont(13, weight: .medium).textSelection(.enabled)
            }
            Spacer(minLength: 0)
            Text(difference)
                .morrowFont(11, weight: .medium)
                .monospacedDigit()
                .fixedSize()
                .foregroundStyle(zone == workspace.timeZoneID ? palette.accent : palette.muted)
                .padding(.horizontal, 7).padding(.vertical, 4)
                .background(zone == workspace.timeZoneID ? palette.tint : palette.soft, in: .rect(cornerRadius: 6))
        }
        .padding(.vertical, 8)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(name + ", " + time + ", " + difference)
        .accessibilityIdentifier("schedule.zone." + zone)
    }

    private var previewStart: Date? {
        guard let time = ClockTime(workspace.clock), let zone = TimeZone(identifier: workspace.timeZoneID) else { return nil }
        let day = LocalDay(containing: workspace.date, in: zone)
        switch ZonedDateResolver.resolve(day: day, hour: time.hour, minute: time.minute, timeZoneID: workspace.timeZoneID) {
        case .valid(let date): return date
        case .ambiguous(let first, let last):
            guard let chosen = workspace.chosenStart, [first, last].contains(chosen) else { return nil }
            return chosen
        case .nonexistent: return nil
        }
    }
    private func offset(_ date: Date, zone: String) -> String {
        let seconds = TimeZone(identifier: zone)?.secondsFromGMT(for: date) ?? 0
        return String(format: "UTC%@%02d:%02d", seconds < 0 ? "−" : "+", abs(seconds) / 3600, abs(seconds) % 3600 / 60)
    }
}
