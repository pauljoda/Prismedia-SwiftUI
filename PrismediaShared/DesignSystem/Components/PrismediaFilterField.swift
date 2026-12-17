import SwiftUI

#if os(iOS) || os(macOS)
    /// An inline filter that shares its glass surface with the search glyph and clear action.
    struct PrismediaFilterField: View {
        let label: LocalizedStringKey
        let prompt: LocalizedStringKey
        @Binding var text: String
        @FocusState private var isFocused: Bool

        var body: some View {
            HStack(spacing: PrismediaSpacing.small) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(PrismediaColor.textSecondary)
                    .accessibilityHidden(true)
                TextField(label, text: $text, prompt: Text(prompt).foregroundStyle(PrismediaColor.textSecondary))
                    .accessibilityLabel(Text(label))
                    .textFieldStyle(.plain)
                    .prismediaPlainTextInput()
                    .autocorrectionDisabled()
                    .focused($isFocused)
                    .submitLabel(.search)
                    .padding(.vertical, PrismediaSpacing.extraSmall)
                if !text.isEmpty {
                    Button {
                        text = ""
                        isFocused = true
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(PrismediaColor.textSecondary)
                            .frame(minWidth: PrismediaLayout.minimumHitTarget, minHeight: PrismediaLayout.minimumHitTarget)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Clear filter")
                }
            }
            .font(.subheadline)
            .padding(.leading, PrismediaSpacing.medium)
            .padding(.trailing, text.isEmpty ? PrismediaSpacing.medium : 0)
            .frame(maxWidth: .infinity, minHeight: PrismediaLayout.minimumHitTarget)
            .contentShape(.capsule)
            .onTapGesture { isFocused = true }
            #if os(macOS)
                .glassEffect(.regular.interactive(), in: .rect(cornerRadius: PrismediaRadius.compact))
            #else
                .glassEffect(.regular.interactive(), in: .capsule)
            #endif
        }
    }

    #if DEBUG
        #Preview("Inline filter") {
            @Previewable @State var query = "1080p"
            PrismediaFilterField(label: "Filter releases or indexers", prompt: "Filter releases", text: $query)
                .padding(PrismediaSpacing.large)
                .background(PrismediaBackdrop())
        }
    #endif
#endif
