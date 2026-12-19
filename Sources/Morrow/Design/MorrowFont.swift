import SwiftUI

struct MorrowFont: ViewModifier {
    let size: Double
    let weight: Font.Weight
    let design: Font.Design
    @Environment(\.morrowTextScale) private var scale

    func body(content: Content) -> some View {
        content.font(.system(size: size * scale, weight: weight, design: design))
    }
}

extension View {
    func morrowFont(_ size: Double, weight: Font.Weight = .regular, design: Font.Design = .default) -> some View {
        modifier(MorrowFont(size: size, weight: weight, design: design))
    }
}
