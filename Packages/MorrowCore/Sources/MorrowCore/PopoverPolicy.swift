public struct PopoverPolicy: Sendable {
    public var isPinned: Bool

    public init(isPinned: Bool = false) {
        self.isPinned = isPinned
    }

    public func shouldDismiss(for reason: DismissalReason) -> Bool {
        switch reason {
        case .outsideClick, .escape: isPinned == false
        case .explicitClose, .statusItemClick: true
        }
    }
}
