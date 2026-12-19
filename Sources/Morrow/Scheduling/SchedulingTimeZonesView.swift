import SwiftUI
import MorrowCore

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
                FormField(title: "Time zones, separated by commas", text: $workspace.compareZones,
                          identifier: "schedule.compare-list", placeholder: "Europe/London, America/New_York")
                preview
            }
            Button(workspace.allDay ? "Return to draft" : "Use this time", action: returnToForm)
                .buttonStyle(MorrowButtonStyle(primary: true))
                .disabled(!workspace.allDay && ClockTime(workspace.clock) == nil)
                .accessibilityIdentifier("schedule.use-zone-time")
        }
    }

    private func returnToForm() {
        session.request(workspace.isEditing ? .editing : .schedule)
    }

    @ViewBuilder private var preview: some View {
        if let instant = previewStart {
            ComposerGroup {
                ForEach(zoneIDs, id: \.self) { zone in
                    if zone != workspace.timeZoneID { Divider() }
                    zoneRow(zone, instant: instant)
                }
            }
        } else if ClockTime(workspace.clock) != nil {
            NoteView(text: "Enter a valid 24-hour time. If the clocks change at this time, choose the occurrence in the draft.", warning: true)
        }
        if !invalidZones.isEmpty {
            NoteView(text: "Check " + invalidZones.joined(separator: ", ") + ". Use an IANA time zone such as Europe/London.", warning: true)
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

    private var requestedZones: [String] {
        workspace.compareZones.split(separator: ",").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
    }
    private var zoneIDs: [String] {
        var seen = Set<String>()
        return ([workspace.timeZoneID] + requestedZones).filter { TimeZone(identifier: $0) != nil && seen.insert($0).inserted }
    }
    private var invalidZones: [String] { requestedZones.filter { TimeZone(identifier: $0) == nil } }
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
