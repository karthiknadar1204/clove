import SwiftUI

struct LicenseNoticesView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var library = "Sparkle"

    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            HeadingView(title: "Open-source licenses")
            Picker("Library", selection: $library) {
                Text("Sparkle").tag("Sparkle")
                Text("AppAuth").tag("AppAuth")
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            ScrollView {
                Text(verbatim: notice)
                    .morrowFont(12)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .id(library)
            HStack {
                Spacer()
                Button("Done") { dismiss() }
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(22)
        .frame(width: 530, height: 390)
    }

    private var notice: String {
        guard let url = Bundle.main.url(forResource: library + "-LICENSE", withExtension: "txt"),
              let text = try? String(contentsOf: url, encoding: .utf8) else {
            return "This license could not be opened. Contact Morrow support."
        }
        return text
    }
}
