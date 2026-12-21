import SwiftUI

/// The item the next message will be about. Removable.
struct AssistantContextChip: View {
    let context: AssistantContext
    let onRemove: () -> Void

    var body: some View {
        HStack(spacing: PrismediaSpacing.extraSmall) {
            Image(systemName: context.kind?.thumbnailFallbackSystemImage ?? "scope")
            Text(label).lineLimit(1)
            Button(action: onRemove) {
                Image(systemName: "xmark")
                    .frame(minWidth: 28, minHeight: 28)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Remove \(label) from context"))
        }
        .font(PrismediaTypography.caption)
        .foregroundStyle(PrismediaColor.textSecondary)
        .padding(.leading, PrismediaSpacing.small)
        .background(PrismediaColor.controlFill, in: .rect(cornerRadius: PrismediaRadius.compact))
    }

    private var label: String {
        let title = context.title ?? String(localized: "This item")
        guard let position = context.positionSeconds else { return title }
        return "\(title) · \(AssistantClock.label(position))"
    }
}
