import SwiftUI

/// The prompt field, the context chip, and Send or Stop.
struct AssistantComposer: View {
    @Binding var text: String
    @Binding var includesContext: Bool
    let context: AssistantContext?
    let isStreaming: Bool
    let onSend: () -> Void
    let onStop: () -> Void
    @FocusState private var isFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: PrismediaSpacing.small) {
            if let context, includesContext {
                AssistantContextChip(context: context) { includesContext = false }
            }
            HStack(alignment: .bottom, spacing: PrismediaSpacing.small) {
                TextField("Ask about your library", text: $text, axis: .vertical)
                    .lineLimit(1...5)
                    .focused($isFocused)
                    .submitLabel(.send)
                    .onSubmit(send)
                    .prismediaTextInputStyle()
                if isStreaming {
                    PrismediaButton(String(localized: "Stop"), systemImage: "stop.fill", form: .actionIcon, action: onStop)
                } else {
                    PrismediaButton(String(localized: "Send"), systemImage: "arrow.up", variant: .prominent, form: .actionIcon, action: send)
                        .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
        .padding(PrismediaSpacing.medium)
    }

    private func send() {
        guard !isStreaming else { return }
        onSend()
    }
}
