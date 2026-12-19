import SwiftUI
import MorrowCore

struct GoogleAssociationView: View {
    let local: LocalWorkspace
    @State private var appleCalendar = ""
    @State private var googleCalendar = ""
    @State private var confirmed = false
    @State private var saving = false
    @State private var message: String?

    var body: some View {
        let calendars = local.calendars
        let apple = calendars.filter { GoogleCalendarIdentity.connectionID(sourceID: $0.sourceID) == nil }
        let google = calendars.filter { GoogleCalendarIdentity.connectionID(sourceID: $0.sourceID) != nil }
        DisclosureGroup("Link duplicate Apple and Google calendars") {
            VStack(alignment: .leading, spacing: 12) {
                PreferenceCaption(text: "Choose two copies of the same calendar. Morrow combines events only when their calendar identifiers and original occurrence dates match.")
                if apple.isEmpty || google.isEmpty {
                    PreferenceCaption(text: "Connect both an Apple and a Google calendar to link copies.")
                } else {
                    MorrowPicker("Apple Calendar copy", selection: $appleCalendar, options: choices(apple), systemImage: "calendar")
                        .onChange(of: appleCalendar) { confirmed = false }
                        .accessibilityIdentifier("google.associate-apple")
                    MorrowPicker("Direct Google copy", selection: $googleCalendar, options: choices(google), systemImage: "calendar")
                        .onChange(of: googleCalendar) { confirmed = false }
                        .accessibilityIdentifier("google.associate-direct")
                    Toggle("These are the same calendar", isOn: $confirmed)
                        .disabled(appleCalendar.isEmpty || googleCalendar.isEmpty)
                    Button("Link calendar copies") { save(apple: apple, google: google) }
                        .buttonStyle(MorrowButtonStyle())
                        .disabled(!confirmed || appleCalendar.isEmpty || googleCalendar.isEmpty)
                        .accessibilityIdentifier("google.associate-save")
                }
                ForEach(local.associations) { mapping in
                    Divider()
                    HStack {
                        let first = apple.first { $0.sourceID == mapping.localSourceID && $0.id == mapping.localCalendarID }
                        let second = google.first { GoogleCalendarIdentity.connectionID(sourceID: $0.sourceID) == mapping.connectionID && $0.id == mapping.googleCalendarID }
                        VStack(alignment: .leading, spacing: 4) {
                            PreferenceCaption(text: first.map(description) ?? "Apple calendar unavailable")
                            PreferenceCaption(text: second.map(description) ?? "Google calendar unavailable")
                        }
                        Spacer()
                        Button("Unlink") { persist { try await $0.removeGoogleAssociation(mapping.id) } }
                            .buttonStyle(MorrowButtonStyle())
                    }
                }
                if let message { NoteView(text: message, warning: true) }
            }
            .padding(.top, 8)
        }
        .disabled(saving)
    }

    private func description(_ calendar: SourceCalendar) -> String { calendar.sourceName + " · " + calendar.name }

    private func choices(_ calendars: [SourceCalendar]) -> [MorrowOption<String>] {
        [MorrowOption("", "Choose a calendar")] + calendars.map { MorrowOption($0.key, description($0)) }
    }

    private func save(apple: [SourceCalendar], google: [SourceCalendar]) {
        guard let first = apple.first(where: { $0.key == appleCalendar }),
              let second = google.first(where: { $0.key == googleCalendar }),
              let connection = GoogleCalendarIdentity.connectionID(sourceID: second.sourceID) else {
            message = "Choose two available calendars."
            return
        }
        let mapping = GoogleCalendarAssociation(localSourceID: first.sourceID, localCalendarID: first.id,
                                                connectionID: connection, googleCalendarID: second.id)
        persist { try await $0.saveGoogleAssociation(mapping) }
    }

    private func persist(_ operation: @escaping @MainActor (LocalStore) async throws -> Void) {
        guard let store = local.store else { message = ProviderError.storage.message; return }
        saving = true
        message = nil
        Task {
            defer { saving = false }
            do {
                try await operation(store)
                local.associations = try await store.googleAssociations()
                local.onChange?()
                confirmed = false
            } catch {
                message = (error as? ProviderError ?? .storage).message
            }
        }
    }
}
