import SwiftUI

#if os(iOS) || os(macOS)
    /// The same full path and verification evidence appear in the picker and the audit.
    struct ManualImportFileLabel: View {
        let file: ManualImportFile
        let mapped: Bool

        var body: some View {
            HStack(alignment: .top, spacing: PrismediaSpacing.medium) {
                Image(systemName: file.isDangerous ? "exclamationmark.shield" : "doc")
                    .foregroundStyle(file.isDangerous ? PrismediaColor.warning : PrismediaColor.textSecondary)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: PrismediaSpacing.small) {
                    Text(file.sourceRelativePath).font(.subheadline)
                    Text(ByteCountFormatter.string(fromByteCount: file.sizeBytes, countStyle: .file) + " · " + status)
                        .font(.caption)
                        .foregroundStyle(file.isDangerous ? PrismediaColor.warning : PrismediaColor.textSecondary)
                    if let failure = file.verificationFailure {
                        Text(failure).font(.caption).foregroundStyle(PrismediaColor.warning)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .accessibilityElement(children: .combine)
        }

        private var status: String {
            if file.isDangerous { return "Blocked as potentially dangerous" }
            guard file.isSelectable else { return "Unavailable for mapping" }
            if file.verificationFailure != nil { return "Verification failed. Import will check again." }
            return mapped ? "Mapped" : "Available"
        }
    }
#endif
