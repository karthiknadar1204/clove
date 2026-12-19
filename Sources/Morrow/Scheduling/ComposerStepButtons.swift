import SwiftUI

struct ComposerStepButtons: View {
    @Binding var value: Int
    let range: ClosedRange<Int>
    let step: Int
    let decrease: String
    let increase: String
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(spacing: 3) {
            adjustButton(decrease, symbol: "minus", delta: -step)
            adjustButton(increase, symbol: "plus", delta: step)
        }
        .accessibilityElement(children: .contain)
    }

    private func adjustButton(_ label: String, symbol: String, delta: Int) -> some View {
        let newValue = value.addingReportingOverflow(delta)
        let allowed = !newValue.overflow && range.contains(newValue.partialValue)
        return Button { value = newValue.partialValue } label: {
            Label(label, systemImage: symbol)
                .labelStyle(.iconOnly)
                .morrowFont(11, weight: .semibold)
                .frame(width: 24, height: 24)
                .background(Palette(scheme).tint, in: .rect(cornerRadius: 6))
                .contentShape(.rect)
        }
        .buttonStyle(.borderless)
        .buttonRepeatBehavior(.enabled)
        .disabled(!allowed)
        .help(label)
    }
}
