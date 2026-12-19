public enum ContentState<Value: Sendable>: Sendable {
    case loading
    case empty
    case ready(Value)
    case stale(Value, lastUpdated: String)
    case permissionDenied
    case failed(message: String)
}
