#if DEBUG
import MorrowCore

struct ScreenDescriptor: Identifiable {
    let id: ScreenID
    let title: String
    let group: String
    let purpose: String
    let proposed: Bool
}
#endif
