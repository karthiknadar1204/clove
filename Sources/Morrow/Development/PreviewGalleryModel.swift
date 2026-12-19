#if DEBUG
import Foundation
import Observation
import MorrowCore

@Observable
@MainActor
final class PreviewGalleryModel {
    var selected: ScreenID = .welcome {
        didSet {
            switch selected {
            case .offline: session.agendaState = .stale(DevelopmentFixtures.events, lastUpdated: "09:40")
            case .empty: session.agendaState = .empty
            default: session.agendaState = .ready(DevelopmentFixtures.events)
            }
            if selected == .tomorrow { session.selectedDay = 19 }
            if selected == .month { session.selectedDay = 18 }
            if selected == .allDay { session.model.meetingDraft.allDay = true }
        }
    }
    var largeText = false {
        didSet { session.textScale = largeText ? 1.35 : 1 }
    }
    let session = ShellSession(preview: true)

    init() {
        session.onRequest = { [weak self] screen in self?.selected = screen }
    }
    var descriptor: ScreenDescriptor {
        ScreenCatalog.entries.first { $0.id == selected } ?? ScreenCatalog.entries[0]
    }
    var index: Int { ScreenCatalog.entries.firstIndex { $0.id == selected } ?? 0 }
    func next() { selected = ScreenCatalog.entries[min(index + 1, ScreenCatalog.entries.count - 1)].id }
    func previous() { selected = ScreenCatalog.entries[max(0, index - 1)].id }
}
#endif
