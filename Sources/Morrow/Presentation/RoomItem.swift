import MorrowCore

struct RoomItem: Identifiable, Sendable {
    let id: String
    let title: String
    let provider: ProviderKind
    let url: String
    let route: String
}
