import Foundation

for path in CommandLine.arguments.dropFirst() {
    let file = URL(fileURLWithPath: path, isDirectory: true).appendingPathComponent("Contents/Resources/PrivacyInfo.xcprivacy")
    let data = try Data(contentsOf: file)
    guard var manifest = try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any] else {
        throw CocoaError(.propertyListReadCorrupt)
    }

    // TN3181 requires absent optional arrays instead of the empty ones in AppAuth's resource bundles.
    for key in ["NSPrivacyTrackingDomains", "NSPrivacyAccessedAPITypes", "NSPrivacyCollectedDataTypes"]
        where (manifest[key] as? [Any])?.isEmpty == true {
        manifest.removeValue(forKey: key)
    }
    let xml = try PropertyListSerialization.data(fromPropertyList: manifest, format: .xml, options: 0)
    let notice = "<!-- Modified by Morrow: removed empty optional AppAuth privacy arrays. -->"
    let updated = Data(String(decoding: xml, as: UTF8.self)
        .replacingOccurrences(of: "<plist ", with: "\(notice)\n<plist ").utf8)
    if data != updated { try updated.write(to: file, options: .atomic) }
}
