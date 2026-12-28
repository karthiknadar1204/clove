import SwiftUI

struct MorrowOptionList: View {
    let anchor: PickerAnchor.Choices
    let heightLimit: CGFloat
    let dismiss: () -> Void
    @Environment(\.colorScheme) private var scheme
    @State private var query = ""
    @State private var cursor: Int?
    @State private var initialSelection: [Int]?
    @FocusState private var searchFocused: Bool
    @FocusState private var listFocused: Bool

    private var palette: Palette { Palette(scheme) }
    private var searchable: Bool { anchor.options.count > 8 }
    private var matches: [Int] {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "_", with: " ")
        if term.isEmpty {
            guard searchable else { return Array(anchor.options.indices) }
            let first = (initialSelection ?? anchor.selected).filter { anchor.options.indices.contains($0) }
            return first + anchor.options.indices.filter { !first.contains($0) }
        }
        return anchor.options.indices.filter { anchor.options[$0].localizedStandardContains(term) }
    }

    var body: some View {
        let items = matches
        ScrollViewReader { reader in
            VStack(alignment: .leading, spacing: 5) {
                if searchable || anchor.multiple {
                    HStack(spacing: 8) {
                        if searchable { searchField(items) }
                        if anchor.multiple {
                            Button("Done", action: dismiss)
                                .buttonStyle(.plain).morrowFont(12, weight: .semibold)
                                .foregroundStyle(palette.accent)
                                .padding(.horizontal, 5)
                                .accessibilityIdentifier("picker.done")
                        }
                    }
                }
                ScrollView {
                    LazyVStack(spacing: 2) {
                        if items.isEmpty {
                            Text("No matches").morrowFont(12).foregroundStyle(palette.muted).padding(8)
                        }
                        ForEach(items, id: \.self) { index in row(index) }
                    }
                }
                .scrollBounceBehavior(.basedOnSize)
                .focusable(!searchable).focusEffectDisabled().focused($listFocused)
                .onKeyPress(.return) { accept(items); return .handled }
            }
            .onAppear {
                initialSelection = anchor.selected
                cursor = anchor.selected.first ?? items.first
                if let cursor { reader.scrollTo(cursor, anchor: .center) }
                if searchable { searchFocused = true } else { listFocused = true }
            }
            .onChange(of: query) {
                cursor = items.first
                if let cursor { reader.scrollTo(cursor) }
            }
            .onMoveCommand { direction in
                guard !items.isEmpty, direction == .up || direction == .down else { return }
                let current = cursor.flatMap { items.firstIndex(of: $0) } ?? 0
                let next = items[min(items.count - 1, max(0, current + (direction == .up ? -1 : 1)))]
                cursor = next
                reader.scrollTo(next)
            }
        }
        .padding(7)
        .frame(minHeight: searchable ? heightLimit : nil, maxHeight: heightLimit)
        .fixedSize(horizontal: false, vertical: !searchable)
        .frame(maxWidth: .infinity, alignment: .leading)
        .foregroundStyle(palette.ink)
        .background {
            RoundedRectangle(cornerRadius: 12).fill(palette.elevated)
                .shadow(color: .black.opacity(palette.dark ? 0.4 : 0.15), radius: 12, y: 4)
        }
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(palette.fieldLine).allowsHitTesting(false))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(anchor.title)
        .accessibilityAction(.escape, dismiss)
    }

    private func searchField(_ items: [Int]) -> some View {
        HStack {
            Image(systemName: "magnifyingglass").foregroundStyle(palette.muted)
            TextField("Search \(anchor.title.lowercased())", text: $query)
                .focused($searchFocused)
                .onSubmit { accept(items) }
                .accessibilityIdentifier("picker.search")
            if anchor.multiple && !query.isEmpty {
                Button {
                    query = ""
                    searchFocused = true
                } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(palette.muted)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear search")
                .accessibilityIdentifier("picker.clear")
            }
        }
        .morrowField()
    }

    private func row(_ index: Int) -> some View {
        let selected = anchor.selected.contains(index)
        let name = anchor.options[index]
        return Button { choose(index) } label: {
            HStack(spacing: 8) {
                Text(name).morrowFont(12.5, weight: selected ? .semibold : .regular)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if anchor.multiple {
                    Image(systemName: selected ? "checkmark.square.fill" : "square")
                        .foregroundStyle(selected ? palette.accent : palette.muted)
                        .accessibilityHidden(true)
                } else if selected {
                    Image(systemName: "checkmark").morrowFont(12, weight: .semibold).accessibilityHidden(true)
                }
            }
            .foregroundStyle(selected ? palette.accent : palette.ink)
            .padding(.horizontal, 10).padding(.vertical, 7)
            .frame(minHeight: 32)
            .background(index == cursor ? palette.tint : .clear, in: .rect(cornerRadius: 7))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? [.isSelected] : [])
        .accessibilityLabel(name)
        .onHover { if $0 { cursor = index } }
    }

    private func accept(_ items: [Int]) {
        if let cursor, items.contains(cursor) { choose(cursor) }
    }

    private func choose(_ index: Int) {
        anchor.choose(index)
        if anchor.multiple && searchable { searchFocused = true }
    }
}
