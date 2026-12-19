import Foundation

public enum SchedulingOperationRecovery {
    public static func belongsToEditor(_ operation: GoogleCreationOperation, destination: SchedulingDestination?, draft: GoogleEventDraft?, targetID: String?) -> Bool {
        guard let expected = operation.draft,
              destination == .google(connectionID: expected.connectionID, calendarID: expected.calendarID) else { return false }
        if let targetID { return operation.eventID == targetID }
        return operation.kind == .event && expected == draft
    }

    public static func select(from operations: [GoogleCreationOperation], storedID: String?) -> GoogleCreationOperation? {
        let scheduling = operations.filter { $0.draft?.scheduling != nil }
        // The durable journal is written before the editor receives its operation ID.
        if let pending = scheduling.filter({ [.sending, .unknown].contains($0.state) })
            .min(by: { $0.createdAt < $1.createdAt }) { return pending }
        return scheduling.first { $0.id == storedID }
    }
}
