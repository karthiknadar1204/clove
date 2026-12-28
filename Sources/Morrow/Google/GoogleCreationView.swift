import SwiftUI
import MorrowCore

struct GoogleCreationView: View {
    let screen: ScreenID
    let session: ShellSession
    @Bindable var google: GoogleWorkspace
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ComposerHeading(title: title, backLabel: "Back to meetings") { session.request(.today) }
            switch screen {
            case .generating:
                HStack(alignment: .center, spacing: 12) {
                    ProgressView().controlSize(.small)
                    Text("You can close Morrow while Google processes this request.")
                        .morrowFont(12).fixedSize(horizontal: false, vertical: true)
                }
            case .created:
                result
            case .creationError:
                recovery
            default:
                if google.eventMode { GoogleEventComposer(google: google) }
                else { instant }
            }
            if let message = google.message {
                NoteView(text: message, warning: true).accessibilityIdentifier("google.message")
            }
        }
        .disabled(google.busy && screen != .generating)
    }

    private var title: String {
        switch screen {
        case .generating: google.eventMode ? "Saving event…" : "Creating Meet link…"
        case .created: google.operation?.kind == .meet ? "Meet link ready" : "Google Calendar event saved"
        case .creationError: "Check this request"
        default:
            if !google.eventMode { "Instant meeting" }
            else if google.reviewing { "Review event" }
            else { google.editing == nil ? "New Google event" : "Edit Google event" }
        }
    }

    private var instant: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                Image(systemName: "video.fill")
                    .morrowFont(17).foregroundStyle(Palette(scheme).accent)
                    .frame(width: 40, height: 40)
                    .background(Palette(scheme).tint, in: .rect(cornerRadius: 12))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Google Meet").morrowFont(14, weight: .semibold)
                    Text("Create a link without a calendar event or invitations.")
                        .morrowFont(12).foregroundStyle(Palette(scheme).muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            if google.accounts.isEmpty {
                NoteView(text: "Connect the Google account you’ll use to host meetings.")
                Button("Connect Google") { session.request(.providerPicker) }
                    .buttonStyle(MorrowButtonStyle(primary: true))
                    .accessibilityIdentifier("google.connect")
            } else {
                MorrowPicker("Host account", selection: $google.selectedConnectionID,
                             options: google.accounts.map { MorrowOption($0.id, $0.email) },
                             systemImage: "person.crop.circle")
                    .accessibilityIdentifier("google.host")
                    .onChange(of: google.selectedConnectionID) { google.chooseCalendar() }
                if google.selected?.requiresReauthorization == true {
                    NoteView(text: "Reconnect the selected account before creating a Meet link.", warning: true)
                    Button("Reconnect Google", systemImage: "arrow.clockwise") { google.requestCapability(.createMeet) }
                        .buttonStyle(MorrowButtonStyle(primary: true))
                        .disabled(session.providers?.isAuthorizing == true)
                        .accessibilityIdentifier("google.reconnect")
                } else if google.canCreateMeet {
                    Button("Create Google Meet", systemImage: "plus") { google.create() }
                        .buttonStyle(MorrowButtonStyle(primary: true))
                        .accessibilityIdentifier("google.create-meet")
                } else {
                    NoteView(text: GoogleCapability.createMeet.explanation)
                    Button("Enable Meet creation") { google.requestCapability(.createMeet) }
                        .buttonStyle(MorrowButtonStyle(primary: true))
                        .accessibilityIdentifier("google.enable-meet")
                }
                ComposerGroup {
                    if google.savedDraft != nil {
                        ComposerAction(title: "Continue calendar draft", symbol: "doc.text", accessory: "chevron.right") {
                            google.continueDraft()
                        }
                        .accessibilityIdentifier("google.continue-draft")
                        Divider()
                    }
                    ComposerAction(title: "Schedule a meeting", symbol: "calendar.badge.plus", accessory: "chevron.right") {
                        session.scheduling?.begin()
                    }
                    .accessibilityIdentifier("google.compose-event")
                }
            }
        }
    }

    @ViewBuilder private var result: some View {
        if let operation = google.operation {
            if let event = operation.event {
                ComposerGroup {
                    DetailPair(label: "Event", value: event.summary ?? "Untitled event")
                    Divider()
                    DetailPair(label: "Meet", value: event.conferenceState == "ready" ? "Ready" : event.conferenceState == "failure" ? "Creation failed · event kept" : "Still being prepared")
                }
                if operation.draft?.guests.isEmpty == false {
                    NoteView(text: operation.invitationRequestAccepted == true
                        ? "Google accepted the invitation request. Email delivery is unconfirmed."
                        : "Google saved the event. The invitation request and email delivery are unconfirmed.")
                }
            } else if operation.kind == .meet {
                Text("Copy, open or save your link. No one has been invited.")
                    .morrowFont(12).foregroundStyle(Palette(scheme).muted)
            }
            if let link = operation.meetLink {
                ComposerMeetLink(link: link, session: session, linkID: "google.created-link",
                                 copyID: "google.copy", openID: "google.open")
                Button("Save as a room…", systemImage: "bookmark") { google.saveAsRoom() }
                    .buttonStyle(MorrowButtonStyle(expands: true))
                    .accessibilityIdentifier("google.save-room")
            } else if operation.kind != .meet {
                Button("Check Meet link status") { google.checkResult() }
                    .buttonStyle(MorrowButtonStyle(primary: true))
                    .accessibilityIdentifier("google.check-conference")
            }
            if operation.kind != .meet {
                Button("Edit event title and time…") { google.beginEdit() }
                    .buttonStyle(MorrowButtonStyle()).accessibilityIdentifier("google.edit-event")
            }
            Button("Create another", systemImage: "plus") { google.begin() }
                .buttonStyle(MorrowButtonStyle(quiet: true)).accessibilityIdentifier("google.another")
        }
    }

    private var recovery: some View {
        VStack(alignment: .leading, spacing: 12) {
            let uncertain = google.operation?.state == .unknown || google.operation?.state == .sending
            Text(uncertain ? "Google hasn’t confirmed the result. Morrow kept the request and will wait for you to decide what to do." : "The request failed. Morrow kept your draft.")
                .morrowFont(12).foregroundStyle(Palette(scheme).muted)
            if let failure = google.operation?.failure, let safe = ProviderError(rawValue: failure), safe.message != google.message {
                NoteView(text: safe.message, warning: true)
            }
            if let operation = google.operation, operation.kind != .meet {
                Button("Check the existing event") { google.checkResult() }
                    .buttonStyle(MorrowButtonStyle(primary: true)).accessibilityIdentifier("google.reconcile")
                if operation.kind == .event {
                    Button("Retry with the same event ID") { google.checkResult(retry: true) }
                        .buttonStyle(MorrowButtonStyle()).accessibilityIdentifier("google.retry-event")
                    NoteView(text: "Morrow checks Google for the original event before retrying.")
                }
            }
            if uncertain {
                if google.operation?.kind == .meet {
                    NoteView(text: "Google can’t look up the original link. Creating another link starts a separate meeting.")
                }
                Toggle("I understand a separate action may create another meeting", isOn: $google.acknowledgeUnknown)
                    .morrowFont(12)
                Button("Start a separate action") { google.startSeparateAction() }
                    .buttonStyle(MorrowButtonStyle()).disabled(!google.acknowledgeUnknown)
                    .accessibilityIdentifier("google.separate")
            } else if google.operation?.kind == .edit {
                Button("Reload event and review changes") { google.beginEdit() }
                    .buttonStyle(MorrowButtonStyle()).accessibilityIdentifier("google.reload-edit")
            } else {
                Button("Back to draft") {
                    google.reviewing = false
                    session.request(.instant)
                }
                .buttonStyle(MorrowButtonStyle()).accessibilityIdentifier("google.back-draft")
            }
            Button("Manage Google connections") { session.request(.accounts) }.buttonStyle(MorrowButtonStyle(quiet: true))
        }
    }
}
