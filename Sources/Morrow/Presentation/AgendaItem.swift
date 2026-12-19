import MorrowCore

struct AgendaItem: Identifiable, Sendable {
    let id: String
    let time: String
    let title: String
    let detail: String
    let provider: ProviderKind?
}
