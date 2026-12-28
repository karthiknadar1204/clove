import SwiftUI
import MorrowCore

struct LocalEventDetails: View {
    let origin: EventOrigin
    let session: ShellSession
    @Bindable var workspace: LocalWorkspace
    @Environment(\.colorScheme) private var scheme
    @Environment(\.morrowTextScale) private var scale
    @State private var editingLink = false
    @State private var mutedID: String?

    private var palette: Palette { Palette(scheme) }
    private var actionLayout: AnyLayout {
        scale > 1.3 ? AnyLayout(VStackLayout(spacing: 6)) : AnyLayout(HStackLayout(spacing: 8))
    }

    var body: some View {
        let event = workspace.selectedOccurrence
        VStack(alignment: .leading, spacing: 12) {
            ComposerHeading(title: event?.primary.title ?? "Event unavailable", backLabel: origin.backLabel) {
                session.request(origin.screen)
            }
            if let event {
                Label(LocalEventText.span(event.primary), systemImage: "clock")
                    .morrowFont(12, weight: .medium).foregroundStyle(palette.muted)
                let projection = workspace.projection
                let override = event.records.compactMap { projection.state.localLinks[$0.id] }.first
                let link = projection.link(for: event)
                if let link {
                    meetingLink(link, event: event, multiple: projection.links(for: event).count > 1)
                }
                details(event)
                linkEditor(event, current: link, override: override)
                if let error = workspace.actionError { NoteView(text: error, warning: true) }
                Divider().overlay(palette.line)
                localActions(event)
            } else {
                Text("This event is no longer visible. Go back to choose another event or check your calendars in Settings.")
                    .morrowFont(12).foregroundStyle(palette.muted)
            }
        }
    }

    private func meetingLink(_ link: MeetingURL, event: CanonicalOccurrence, multiple: Bool) -> some View {
        actionLayout {
            Button(multiple ? "Choose meeting link" : link.openingLabel,
                   systemImage: link.isGoogleMeet ? "video.fill" : "arrow.up.right") {
                session.openMeeting(event)
            }
            .buttonStyle(MorrowButtonStyle(primary: true))
            .accessibilityIdentifier("event.open-links")
            Button("Copy link", systemImage: "square.on.square") { workspace.copy(link) }
                .buttonStyle(MorrowButtonStyle(expands: scale > 1.3))
                .accessibilityIdentifier("event.copy-link")
        }
    }

    private func details(_ event: CanonicalOccurrence) -> some View {
        let item = event.primary
        let calendar = workspace.calendars.first {
            $0.sourceID == item.identity.sourceID && $0.id == item.identity.calendarID
        }
        return VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 10) {
                Image(systemName: "calendar").foregroundStyle(palette.accent)
                    .frame(width: 32, height: 32).background(palette.tint, in: .rect(cornerRadius: 9))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text(calendar?.name ?? "Calendar").morrowFont(13, weight: .semibold)
                    Text(event.writableIdentity == nil ? "Read-only · Manage in your calendar app" : "Organizer · Editable")
                        .morrowFont(11).foregroundStyle(palette.muted)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if event.writableIdentity != nil {
                    Button("Edit", systemImage: "pencil") { session.scheduling?.edit(event) }
                        .buttonStyle(MorrowButtonStyle())
                        .accessibilityLabel("Edit meeting").accessibilityIdentifier("schedule.edit")
                }
            }
            if item.isRecurring {
                Label("Recurring event", systemImage: "repeat").morrowFont(11).foregroundStyle(palette.muted)
            }
            if !item.location.isEmpty {
                Label(item.location, systemImage: "mappin.and.ellipse")
                    .morrowFont(12).textSelection(.enabled)
            }
            if !item.notes.isEmpty {
                DisclosureGroup("Notes") {
                    Text(item.notes).morrowFont(12).textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 6)
                }.morrowFont(12, weight: .medium)
            }
            if item.span.isAllDay {
                Text("All-day events are excluded from the next call.")
                    .morrowFont(11).foregroundStyle(palette.muted)
            }
        }
        .padding(12)
        .background(palette.elevated, in: .rect(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(palette.line))
    }

    private func linkEditor(_ event: CanonicalOccurrence, current: MeetingURL?, override: MeetingURL?) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            if let current {
                Text(current.value).morrowFont(11.5, design: .monospaced)
                    .textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
                    .padding(9).frame(maxWidth: .infinity, alignment: .leading)
                    .background(palette.soft, in: .rect(cornerRadius: 8))
            }
            if current == nil || editingLink {
                FormField(title: "Local meeting link", text: $workspace.localLinkDraft, identifier: "event.local-link",
                          placeholder: "https://meet.google.com/…")
                Text("Changes apply only on this Mac. Guests keep the original event.")
                    .morrowFont(11).foregroundStyle(palette.muted)
                actionLayout {
                    if current != nil {
                        Button("Cancel") { editingLink = false }
                            .buttonStyle(MorrowButtonStyle(expands: scale > 1.3))
                    }
                    Button("Save local link") { workspace.saveLocalLink { editingLink = false } }
                        .accessibilityIdentifier("event.save-local-link")
                        .buttonStyle(MorrowButtonStyle(expands: true))
                }
            } else {
                actionLayout {
                    Button(override == nil ? "Use a local link" : "Edit local link", systemImage: "link") {
                        workspace.localLinkDraft = override?.value ?? ""
                        editingLink = true
                    }
                    .accessibilityIdentifier("event.edit-local-link")
                    if override != nil {
                        Button("Remove local link", systemImage: "minus.circle", action: workspace.removeLocalLink)
                            .accessibilityIdentifier("event.remove-local-link")
                    }
                }
                .buttonStyle(MorrowButtonStyle(quiet: true, expands: true))
            }
        }
        .onChange(of: event.id, initial: true) {
            workspace.localLinkDraft = override?.value ?? ""
            editingLink = false
        }
        .onChange(of: override) {
            workspace.localLinkDraft = override?.value ?? ""
        }
    }

    private func localActions(_ event: CanonicalOccurrence) -> some View {
        actionLayout {
            if let attention = session.attention, let muted = attention.mutedState(for: event) {
                let silenced = muted || mutedID == event.id
                Button(silenced ? "Reminders muted" : "Mute reminders", systemImage: "bell.slash") {
                    attention.mute(event: event)
                    if attention.mutedState(for: event) == true { mutedID = event.id }
                }
                .disabled(silenced)
                .accessibilityHint("Applies to this occurrence only")
                .accessibilityIdentifier("attention.mute-event")
            }
            Button("Hide on this Mac", systemImage: "eye.slash") {
                workspace.hide(event)
                session.request(.today)
            }
            .accessibilityHint("Hides this occurrence only")
            .accessibilityIdentifier("event.hide")
        }
        .buttonStyle(MorrowButtonStyle(quiet: true, expands: true))
    }
}
