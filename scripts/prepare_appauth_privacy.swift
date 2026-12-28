import Foundation

for path in CommandLine.arguments.dropFirst() {
    let file = URL(fileURLWithPath: path, isDirectory: true).appendingPathComponent("Contents/Resources/PrivacyInfo.xcprivacy")
    let data = try Data(contentsOf: file)
    var format = PropertyListSerialization.PropertyListFormat.xml
    guard var manifest = try PropertyListSerialization.propertyList(from: data, format: &format) as? [String: Any] else {
        throw CocoaError(.propertyListReadCorrupt)
    }

    // TN3181 requires absent optional arrays instead of the empty ones in AppAuth's resource bundles.
    for key in ["NSPrivacyTrackingDomains", "NSPrivacyAccessedAPITypes", "NSPrivacyCollectedDataTypes"]
        where (manifest[key] as? [Any])?.isEmpty == true {
        manifest.removeValue(forKey: key)
    }
    let updated = try PropertyListSerialization.data(fromPropertyList: manifest, format: format, options: 0)
    if data != updated { try updated.write(to: file, options: .atomic) }
}
