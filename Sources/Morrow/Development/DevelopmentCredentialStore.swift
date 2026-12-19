#if DEBUG
import Foundation
import MorrowCore

actor DevelopmentCredentialStore: CredentialStore {
    private var items: [String: Data] = [:]
    func read(_ reference: String) -> Data? { items[reference] }
    func save(_ data: Data, reference: String) { items[reference] = data }
    func remove(_ reference: String) { items[reference] = nil }
}
#endif
