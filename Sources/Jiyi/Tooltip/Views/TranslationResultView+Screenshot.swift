// Modified by Targo contributors.
import SwiftUI

extension TranslationResultView {
    // MARK: - Screenshot (AI vision) result

    @ViewBuilder
    func screenshotItems(_ output: TranslationOutput, isStreaming: Bool) -> some View {
        let items = output.items
        if items.isEmpty || (items.count == 1 && items[0].isEmpty) {
            if isStreaming {
                ProgressView().controlSize(.small)
                    .accessibilityLabel(L.pick("Translating", "正在翻译"))
            }
        } else {
            VStack(alignment: .leading, spacing: 4) {
                ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                    HStack(alignment: .firstTextBaseline, spacing: 7) {
                        if items.count > 1 {
                            Text("•").foregroundStyle(.tertiary).accessibilityHidden(true)
                        }
                        Text(TooltipMarkdown.render(item))
                            .textSelection(.enabled)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        if !isStreaming {
                            CopyButton(text: item)
                        }
                    }
                    .font(typography.primary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
