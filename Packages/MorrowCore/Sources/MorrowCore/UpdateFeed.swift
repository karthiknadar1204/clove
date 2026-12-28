import Foundation

public enum UpdateFeed: Equatable, Sendable {
    case paused
    case local(UInt16)
    case distribution
    case invalid

    public init(configuration: String?) {
        guard let configuration, !configuration.isEmpty else {
            self = .paused
            return
        }
        if configuration == Self.distribution.address {
            self = .distribution
            return
        }
        guard let port = URL(string: configuration)?.port,
              let number = UInt16(exactly: port), number >= 1024,
              configuration == Self.local(number).address else {
            self = .invalid
            return
        }
        self = .local(number)
    }

    public var address: String? {
        switch self {
        case .paused, .invalid: nil
        case .local(let port): "http://127.0.0.1:\(port)/appcast.xml"
        case .distribution: "https://meetmorrow.space/updates/morrow/appcast.xml"
        }
    }
}
