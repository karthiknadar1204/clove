import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

struct ExportedTest: Decodable {
    let attachments: [ExportedAttachment]
}

struct ExportedAttachment: Decodable {
    let suggestedHumanReadableName: String
    let exportedFileName: String
}

let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let source = CommandLine.arguments.count > 1 ? URL(fileURLWithPath: CommandLine.arguments[1]) : root.appendingPathComponent("build/phase01-appearance-attachments")
let output = CommandLine.arguments.count > 2 ? URL(fileURLWithPath: CommandLine.arguments[2]) : root.appendingPathComponent("docs/phase-01/screenshots")
try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
let manifest = try JSONDecoder().decode([ExportedTest].self, from: Data(contentsOf: source.appendingPathComponent("manifest.json")))
for test in manifest {
    for file in test.attachments where file.suggestedHumanReadableName.hasPrefix("native-") || file.suggestedHumanReadableName.hasPrefix("phase02-") {
        let name = file.suggestedHumanReadableName.components(separatedBy: "_0_")[0]
        let input = source.appendingPathComponent(file.exportedFileName)
        let isPopover = name.hasPrefix("native-") || !name.contains("visibility")
        let inset = isPopover ? 26 : 0
        guard let imageSource = CGImageSourceCreateWithURL(input as CFURL, nil),
              let image = CGImageSourceCreateImageAtIndex(imageSource, 0, nil),
              let cropped = image.cropping(to: CGRect(x: inset, y: inset, width: image.width - inset * 2, height: image.height - inset * 2)),
              let context = CGContext(data: nil, width: cropped.width, height: cropped.height, bitsPerComponent: 8,
                                      bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        let bounds = CGRect(x: 0, y: 0, width: cropped.width, height: cropped.height)
        context.addPath(CGPath(roundedRect: bounds, cornerWidth: isPopover ? 58 : 30, cornerHeight: isPopover ? 58 : 30, transform: nil))
        context.clip()
        context.draw(cropped, in: bounds)
        guard let result = context.makeImage(),
              let destination = CGImageDestinationCreateWithURL(output.appendingPathComponent(name + ".png") as CFURL,
                                                               UTType.png.identifier as CFString, 1, nil) else {
            throw CocoaError(.fileWriteUnknown)
        }
        CGImageDestinationAddImage(destination, result, nil)
        guard CGImageDestinationFinalize(destination) else { throw CocoaError(.fileWriteUnknown) }
        print(name)
    }
}
