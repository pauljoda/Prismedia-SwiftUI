import SwiftUI

struct AdministrativeFileRootRow: View {
    let root: AdministrativeFileRoot

    var body: some View {
        HStack(alignment: .top, spacing: PrismediaSpacing.medium) {
            Image(systemName: root.enabled ? "externaldrive.fill" : "externaldrive.badge.xmark")
                .foregroundStyle(PrismediaColor.textSecondary)
            VStack(alignment: .leading, spacing: PrismediaSpacing.small) {
                Text(root.label).font(.headline)
                HStack(spacing: PrismediaSpacing.small) {
                    if root.isReadOnly { Label("Read Only", systemImage: "lock") }
                    if !root.enabled { Label("Scanning Off", systemImage: "pause.circle") }
                }
                .font(.caption)
                .foregroundStyle(PrismediaColor.textSecondary)
                Text(root.path)
                    .font(.caption)
                    .foregroundStyle(PrismediaColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(PrismediaColor.textMuted)
                .accessibilityHidden(true)
        }
        .padding(.vertical, PrismediaSpacing.small)
        .accessibilityElement(children: .combine)
    }
}
