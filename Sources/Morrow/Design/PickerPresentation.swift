import SwiftUI

@MainActor
@Observable
final class PickerPresentation {
    var active: UUID?

    func dismiss() { active = nil }
}

struct PickerAnchor: PreferenceKey {
    struct Choices {
        let title: String
        let options: [String]
        let selected: Int?
        let choose: @MainActor (Int) -> Void
    }

    enum Content {
        case list(Choices)
        case calendar(MorrowDayPicker.Selection)
    }

    let bounds: Anchor<CGRect>
    let content: Content

    init(bounds: Anchor<CGRect>, title: String, options: [String], selected: Int?, choose: @escaping @MainActor (Int) -> Void) {
        self.bounds = bounds
        content = .list(Choices(title: title, options: options, selected: selected, choose: choose))
    }

    init(bounds: Anchor<CGRect>, calendar: MorrowDayPicker.Selection) {
        self.bounds = bounds
        content = .calendar(calendar)
    }

    static var defaultValue: Self? { nil }
    static func reduce(value: inout Self?, nextValue: () -> Self?) {
        if let next = nextValue() { value = next }
    }
}

private struct PickerOverlay: View {
    let anchor: PickerAnchor
    let dismiss: () -> Void

    var body: some View {
        GeometryReader { geometry in
            Color.clear.contentShape(.rect)
                .onTapGesture(perform: dismiss)
                .accessibilityHidden(true)
                .overlay(alignment: .topLeading) {
                    panel(at: geometry[anchor.bounds], in: geometry.size)
                }
                .onExitCommand(perform: dismiss)
        }
    }

    @ViewBuilder
    private func panel(at bounds: CGRect, in size: CGSize) -> some View {
        let below = size.height - bounds.maxY - 12
        let above = bounds.minY - 12
        switch anchor.content {
        case .list(let choices):
            let desired = choices.options.count > 8 ? 288 : CGFloat(choices.options.count) * 34 + 12
            let opensUp = below < desired && above > below
            let width = min(max(bounds.width, 252), size.width - 20)
            let height = max(90, min(288, opensUp ? above : below))
            MorrowOptionList(anchor: choices, heightLimit: height, dismiss: dismiss)
                .frame(width: width)
                .frame(height: height, alignment: opensUp ? .bottom : .top)
                .offset(x: max(10, min(bounds.minX, size.width - width - 10)),
                        y: opensUp ? max(6, bounds.minY - height - 5) : bounds.maxY + 5)
        case .calendar(let selection):
            let width = min(max(bounds.width, 320), size.width - 20)
            let opensUp = above > below
            let height = min(size.height - 20, max(288, max(above, below)))
            let top = opensUp ? bounds.minY - height - 6 : bounds.maxY + 6
            MorrowDayPicker(selection: selection, dismiss: dismiss)
                .frame(width: width, height: height, alignment: opensUp ? .bottom : .top)
                .offset(x: max(10, min(bounds.minX, size.width - width - 10)),
                        y: max(10, min(top, size.height - height - 10)))
        }
    }
}

extension View {
    func pickerHost(_ presentation: PickerPresentation) -> some View {
        self
            .environment(presentation)
            .accessibilityHidden(presentation.active != nil)
            .allowsHitTesting(presentation.active == nil)
            .overlayPreferenceValue(PickerAnchor.self) { anchor in
                if let active = presentation.active, let anchor {
                    PickerOverlay(anchor: anchor, dismiss: presentation.dismiss).id(active)
                }
            }
    }
}
