#if DEBUG
import SwiftUI
import MorrowCore

struct PreviewGalleryView: View {
    @Bindable var model: PreviewGalleryModel

    var body: some View {
        @Bindable var session = model.session
        HStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 9) {
                    Text("DESIGN PREVIEWS").font(.caption).foregroundStyle(.secondary).padding(.bottom, 8)
                    ForEach(Array(Set(ScreenCatalog.entries.map(\.group))).sorted(), id: \.self) { group in
                        Text(group).font(.headline).padding(.top, 10)
                        ForEach(ScreenCatalog.entries.filter { $0.group == group }) { descriptor in
                            Button { model.selected = descriptor.id } label: {
                                Text(descriptor.title).morrowFont(12).frame(maxWidth: .infinity, alignment: .leading).padding(7)
                                    .background(model.selected == descriptor.id ? Color.accentColor.opacity(0.15) : .clear, in: .rect(cornerRadius: 7))
                            }.buttonStyle(.plain).accessibilityIdentifier("preview.pick.\(descriptor.id.rawValue)")
                        }
                    }
                }.padding(16)
            }.frame(width: 220).background(.quaternary.opacity(0.2))
            Divider()
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(model.descriptor.title).font(.title3).accessibilityIdentifier("preview.title")
                    Spacer()
                    Button("Previous", systemImage: "chevron.left", action: model.previous).labelStyle(.iconOnly).disabled(model.index == 0).accessibilityIdentifier("preview.previous")
                    Text("\(model.index + 1) / 79").monospacedDigit()
                    Button("Next", systemImage: "chevron.right", action: model.next).labelStyle(.iconOnly).disabled(model.index == 78).accessibilityIdentifier("preview.next")
                }
                HStack {
                    Text(model.selected.rawValue).font(.caption.monospaced()).accessibilityIdentifier("preview.screen-id")
                    Spacer()
                    Toggle("Large text", isOn: $model.largeText).toggleStyle(.checkbox).accessibilityIdentifier("preview.large-text")
                    Picker("Appearance", selection: $session.appearance) {
                        ForEach(AppAppearance.allCases) { Text($0.rawValue).tag($0) }
                    }.frame(width: 230).accessibilityIdentifier("preview.appearance")
                }
                Text(model.descriptor.proposed ? "PROPOSED · Requires visual review · Functionality belongs to Phase 05" : "Approved screen · Functional owner Phase \(String(format: "%02d", model.selected.ownerPhase))")
                    .font(.caption).foregroundStyle(.secondary)
                ScrollView([.vertical, .horizontal]) {
                    ShellSurface(screen: model.selected, session: model.session)
                        .frame(width: [.schedule, .editing, .allDay].contains(model.selected) ? 650 : 432, height: model.selected == .roomEditor ? 500 : model.selected == .month ? 727 : 697)
                        .clipShape(.rect(cornerRadius: 20))
                        .overlay(RoundedRectangle(cornerRadius: 20).stroke(.secondary.opacity(0.25)))
                        .padding(15)
                }.frame(maxWidth: .infinity, maxHeight: .infinity)
            }.padding(18)
        }.frame(minWidth: 750, minHeight: 560)
    }
}
#endif
