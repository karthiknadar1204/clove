import Foundation

public extension MeetingURL {
    var canOpenInBrowser: Bool {
        guard let parts = URLComponents(string: value), parts.scheme == "https", parts.user == nil, parts.password == nil else { return false }
        return !(parts.path + (parts.query ?? "")).unicodeScalars.contains { CharacterSet.controlCharacters.contains($0) }
    }
    var isGoogleMeet: Bool {
        guard canOpenInBrowser, let parts = URLComponents(string: value), parts.host == "meet.google.com", parts.port == nil,
              parts.path == parts.percentEncodedPath, parts.path.count <= 129 else { return false }
        return parts.path.range(of: #"^/[a-z]+-[a-z]+-[a-z]+$"#, options: .regularExpression) != nil
    }
    var openingLabel: String { isGoogleMeet ? "Join Google Meet" : "Open link" }
}

public enum MeetLinks {
    public static func discover(structured: [MeetingURL], location: String, notes: String) -> [MeetingURL] {
        var result = structured.filter(\.canOpenInBrowser)
        let text = location + "\n" + notes
        if let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) {
            for match in detector.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
                if let url = match.url, let link = try? MeetingURL(url.absoluteString), link.canOpenInBrowser { result.append(link) }
            }
        }
        var seen: Set<MeetingURL> = []
        return result.filter { seen.insert($0).inserted }
    }
}
