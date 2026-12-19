import SwiftUI

struct RoomCard: View {
    let room: RoomItem
    let session: ShellSession
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: "video").foregroundStyle(Palette(scheme).provider(room.provider))
                    .frame(width: 30, height: 30).background(Palette(scheme).provider(room.provider).opacity(0.12), in: .rect(cornerRadius: 9)).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Button(room.title) { session.request(.roomEditor) }
                        .buttonStyle(.plain).morrowFont(13, weight: .semibold)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("\(room.provider.rawValue) · Work account").morrowFont(11).foregroundStyle(Palette(scheme).muted)
                }.frame(maxWidth: .infinity, alignment: .leading)
                IconButton(title: "Edit \(room.title)", symbol: "ellipsis") { session.request(.roomEditor) }
            }
            Label(room.url, systemImage: "link").morrowFont(10.5, design: .monospaced)
                .foregroundStyle(Palette(scheme).muted).frame(maxWidth: .infinity, alignment: .leading)
                .padding(8).background(Palette(scheme).soft, in: .rect(cornerRadius: 7))
            HStack(spacing: 8) {
                Text(room.route).morrowFont(10).foregroundStyle(Palette(scheme).muted).frame(maxWidth: .infinity, alignment: .leading)
                Button("Copy", systemImage: "square.on.square") { session.unavailable("Copying a saved meeting link", phase: 2) }.buttonStyle(MorrowButtonStyle(quiet: true))
                Button("Open", systemImage: "arrow.up.right") { session.unavailable("Opening a saved meeting link", phase: 4) }.buttonStyle(MorrowButtonStyle())
            }
        }.padding(14).background(Palette(scheme).elevated, in: .rect(cornerRadius: 13))
            .overlay(RoundedRectangle(cornerRadius: 13).stroke(Palette(scheme).line))
    }
}
