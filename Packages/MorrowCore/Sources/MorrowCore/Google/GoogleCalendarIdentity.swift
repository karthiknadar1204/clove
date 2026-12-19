import Foundation

/// A separate source per direct Google calendar, without name-based matching.
public enum GoogleCalendarIdentity {
    public static func sourceID(connectionID: String, calendarID: String) -> String {
        "google/" + connectionID + "/" + Data(calendarID.utf8).base64EncodedString()
    }
    public static func connectionID(sourceID: String) -> String? {
        let parts = sourceID.split(separator: "/", maxSplits: 2)
        return parts.count == 3 && parts[0] == "google" ? String(parts[1]) : nil
    }
}
