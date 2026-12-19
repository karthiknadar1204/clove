struct MorrowOption<Value: Hashable>: Identifiable {
    let id: Value
    let name: String

    init(_ id: Value, _ name: String) {
        self.id = id
        self.name = name
    }
}
