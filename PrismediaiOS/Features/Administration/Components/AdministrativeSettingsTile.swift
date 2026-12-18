import SwiftUI

#if os(iOS)
    struct AdministrativeSettingsTile: View {
        let title: String
        let description: String
        let symbol: String
        let accent: Color
        let action: () -> Void

        var body: some View {
            Button(action: action) {
                HStack(alignment: .firstTextBaseline, spacing: PrismediaSpacing.medium) {
                    Image(systemName: symbol).foregroundStyle(accent).accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: PrismediaSpacing.small) {
                        Text(title).font(.headline)
                        Text(description).font(.subheadline).foregroundStyle(PrismediaColor.textSecondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                    Image(systemName: "chevron.right").font(.caption.weight(.semibold))
                        .foregroundStyle(PrismediaColor.textMuted).accessibilityHidden(true)
                }
                .padding(PrismediaSpacing.medium)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                .prismediaPanel()
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
        }
    }
#endif
