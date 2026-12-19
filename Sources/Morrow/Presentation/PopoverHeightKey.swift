import SwiftUI
import MorrowCore

struct PopoverHeightKey: PreferenceKey {
    static let defaultValue: [ScreenID: CGFloat] = [:]
    static func reduce(value: inout [ScreenID: CGFloat], nextValue: () -> [ScreenID: CGFloat]) {
        value.merge(nextValue(), uniquingKeysWith: +)
    }
}

extension View {
    func measurePopoverHeight(for screen: ScreenID) -> some View {
        background {
            GeometryReader { geometry in
                Color.clear.preference(key: PopoverHeightKey.self, value: [screen: geometry.size.height])
            }
        }
    }
}
