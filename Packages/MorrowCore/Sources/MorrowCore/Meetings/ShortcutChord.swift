import Foundation

public enum ShortcutAction: String, Codable, CaseIterable, Identifiable, Sendable {
    case openMenu, nextMeet
    public var id: String { rawValue }
    public var title: String { self == .openMenu ? "Open Morrow" : "Open next Google Meet" }
}

public struct ShortcutModifiers: OptionSet, Codable, Hashable, Sendable {
    public let rawValue: UInt32
    public init(rawValue: UInt32) { self.rawValue = rawValue }
    public static let command = Self(rawValue: 1)
    public static let option = Self(rawValue: 2)
    public static let control = Self(rawValue: 4)
    public static let shift = Self(rawValue: 8)
    public var symbols: String {
        [(Self.control, "⌃"), (.option, "⌥"), (.shift, "⇧"), (.command, "⌘")].filter { contains($0.0) }.map(\.1).joined()
    }
}

public struct ShortcutChord: Codable, Hashable, Sendable {
    public let keyCode: UInt32
    public let modifiers: ShortcutModifiers
    public let keyLabel: String
    public init(keyCode: UInt32, modifiers: ShortcutModifiers, keyLabel: String) {
        self.keyCode = keyCode; self.modifiers = modifiers; self.keyLabel = keyLabel
    }
    public var display: String { modifiers.symbols + keyLabel.uppercased() }
    public var isAllowed: Bool {
        guard keyCode < 128, modifiers.rawValue < 16, !keyLabel.isEmpty, keyLabel.count < 12,
              modifiers.contains(.command) || modifiers.contains(.control), ![36, 48, 53, 51, 117].contains(keyCode) else { return false }
        if modifiers == .command && [49, 12, 13, 4, 46, 43, 18, 19, 20, 3].contains(keyCode) { return false }
        if modifiers == [.command, .shift] && keyCode == 45 { return false }
        if modifiers == .control && keyCode == 49 { return false }
        return true
    }
}
