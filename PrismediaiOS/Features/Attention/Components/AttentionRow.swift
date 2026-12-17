#if os(iOS)
    import SwiftUI

    /// Row labels remain legible at narrow widths and with accessibility text.
    struct AttentionRow: View {
        let title: LocalizedStringKey
        let symbol: String
        let count: Int
        var subtitle: LocalizedStringKey?
        let action: () -> Void

        var body: some View {
            Button(action: action) {
                HStack(spacing: PrismediaSpacing.medium) {
                    Image(systemName: symbol)
                        .foregroundStyle(.secondary)
                        .imageScale(.large)
                        .frame(width: PrismediaSpacing.extraExtraLarge)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: PrismediaSpacing.extraSmall) {
                        Text(title).font(.body.weight(.medium))
                        if let subtitle {
                            Text(subtitle).font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    Text(count, format: .number)
                        .monospacedDigit()
                        .fixedSize()
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.tertiary)
                        .accessibilityHidden(true)
                }
                .frame(maxWidth: .infinity, minHeight: PrismediaLayout.minimumHitTarget, alignment: .leading)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
        }
    }

    #Preview("Review row") {
        List {
            AttentionRow(title: "Failed downloads", symbol: "arrow.down.circle", count: 3,
                         subtitle: "Inspect the latest failure") {}
        }
        .preferredColorScheme(.dark)
    }
#endif
