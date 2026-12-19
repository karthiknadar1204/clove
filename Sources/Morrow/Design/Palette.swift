import SwiftUI
import MorrowCore

struct Palette {
    let dark: Bool
    init(_ scheme: ColorScheme) { dark = scheme == .dark }
    var paper: Color { color(0xfcfcfe, 0x24252d) }
    var ink: Color { color(0x292936, 0xf1eff8) }
    var muted: Color { color(0x6e6b7a, 0xb7b3c7) }
    var line: Color { color(0xe7e6ee, 0x3c3b49) }
    var soft: Color { color(0xf2f1f7, 0x30303b) }
    var field: Color { color(0xffffff, 0x2b2c36) }
    var fieldLine: Color { color(0xdad9e6, 0x494958) }
    var elevated: Color { color(0xffffff, 0x2c2d37) }
    var accent: Color { color(0x6b57cf, 0xbcaaff) }
    var onAccent: Color { color(0xffffff, 0x28203c) }
    var tint: Color { color(0xf0ecff, 0x363047) }
    var tintLine: Color { color(0xe3dcfb, 0x514568) }
    var warning: Color { color(0x916025, 0xefc78f) }
    var warningBackground: Color { color(0xfff5e8, 0x3d342a) }
    func provider(_ provider: ProviderKind?) -> Color {
        switch provider {
        case .google: color(0x287b65, 0x85ceb4)
        case .zoom: color(0x407aca, 0x91baff)
        case .teams: color(0x7964c0, 0xc3afff)
        case nil: line
        }
    }
    private func color(_ light: Int, _ dark: Int) -> Color {
        let value = self.dark ? dark : light
        return Color(red: Double((value >> 16) & 255) / 255,
                     green: Double((value >> 8) & 255) / 255,
                     blue: Double(value & 255) / 255)
    }
}
