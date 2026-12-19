import SwiftUI

enum AppAppearance: String, CaseIterable, Identifiable {
    case system = "Follow macOS"
    case light = "Light"
    case dark = "Dark"
    var id: Self { self }
    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}
