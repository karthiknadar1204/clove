import Foundation

public enum LocalDataError: Error, Equatable, Sendable {
    case invalidDate, invalidURL, missingRoomName, duplicateRoom, invalidSnapshot
    case calendarPermission, calendarReadFailed, storageUnavailable, corruptDatabase, corruptPayload
    case migrationFailed, unsupportedSchema(Int)

    public var safeDescription: String {
        switch self {
        case .invalidDate: "Choose a valid date and time range."
        case .invalidURL: "Enter a complete HTTPS link without a username or password."
        case .missingRoomName: "Use a bookmark name between 1 and 240 characters."
        case .duplicateRoom: "That link is already saved. Edit the existing bookmark instead."
        case .invalidSnapshot: "The calendar snapshot could not be validated. The previous snapshot was kept."
        case .calendarPermission: "Full Calendar access is needed to read the agenda. Saved links are still available."
        case .calendarReadFailed: "Apple Calendar could not be read. The last successful local snapshot is kept."
        case .storageUnavailable: "Local data could not be opened or saved. Existing files have not been reset."
        case .corruptDatabase, .corruptPayload: "Local data needs recovery. Keep the files and restore a known-good backup; the app has not reset them."
        case .migrationFailed: "The local upgrade failed. Existing database files are kept; use a pre-migration backup when available."
        case .unsupportedSchema: "This local database belongs to a newer app version. Open it with that version."
        }
    }
}
