public enum ProviderKind: String, CaseIterable, Codable, Sendable, Identifiable {
    case google = "Google Meet"
    case zoom = "Zoom"
    case teams = "Teams"
    public var id: Self { self }
}
