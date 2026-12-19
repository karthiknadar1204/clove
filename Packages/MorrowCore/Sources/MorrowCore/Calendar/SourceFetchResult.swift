public enum SourceFetchResult: Sendable {
    case success(SourceSnapshot)
    case failure(sourceID: String, category: RefreshFailure)
}
