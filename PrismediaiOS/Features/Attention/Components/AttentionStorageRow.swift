#if os(iOS)
    import SwiftUI

    struct AttentionStorageRow: View {
        let issue: AttentionStorageIssue
        let status: AttentionScanStatus?
        let open: (AttentionAction) -> Void
        let retry: () -> Void

        var body: some View {
            VStack(alignment: .leading, spacing: PrismediaSpacing.medium) {
                HStack(alignment: .firstTextBaseline, spacing: PrismediaSpacing.small) {
                    Image(systemName: issue.canRetry ? "pause.circle" : "exclamationmark.triangle")
                        .foregroundStyle(issue.canRetry ? PrismediaColor.warning : PrismediaColor.destructive)
                    Text(issue.label).font(.headline).fixedSize(horizontal: false, vertical: true)
                }
                VStack(alignment: .leading, spacing: PrismediaSpacing.extraSmall) {
                    Text(summary).font(.subheadline.weight(.medium))
                    if let status {
                        Text(status.message).font(.callout)
                    } else {
                        Text(instruction).font(.subheadline).foregroundStyle(.secondary)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: PrismediaSpacing.small) { actions }.fixedSize(horizontal: true, vertical: false)
                    VStack(alignment: .leading, spacing: PrismediaSpacing.small) { actions }
                }
            }
            .labelStyle(.titleAndIcon)
            .padding(.vertical, PrismediaSpacing.small)
        }

        private var summary: String {
            let count = issue.affectedFiles
            if issue.canRetry {
                return count == 1
                    ? String(localized: "Scan paused · 1 file missing")
                    : String(localized: "Scan paused · \(count.formatted()) files missing")
            }
            let state = issue.empty ? String(localized: "Appears empty") : String(localized: "Unavailable")
            let files = count == 1
                ? String(localized: "1 file indexed")
                : String(localized: "\(count.formatted()) files indexed")
            return "\(state) · \(files)"
        }

        private var instruction: LocalizedStringKey {
            issue.canRetry
                ? "Your catalog is intact. Reconnect the storage before retrying."
                : "Check the folder and its connection before scanning again."
        }

        @ViewBuilder private var actions: some View {
            if issue.canRetry && (status == nil || status == .failed || status == .requesting) {
                PrismediaButton(
                    String(localized: "Retry Scan"), systemImage: "arrow.clockwise",
                    isLoading: status == .requesting, action: retry
                )
                .accessibilityIdentifier("attention.retry.\(issue.id.uuidString.lowercased())")
            }
            if status == .queued || status == .noNewScan {
                PrismediaButton(String(localized: "Open Jobs"), systemImage: "waveform.path.ecg") {
                    open(.jobs)
                }
            }
            PrismediaButton(String(localized: "Inspect"), systemImage: "folder") { open(.library(issue.id)) }
                .accessibilityLabel("Inspect \(issue.label)")
        }
    }

    #Preview("Protected scan") {
        List {
            AttentionStorageRow(
                issue: .init(libraryRootId: UUID(), label: "Films", affectedFiles: 28, empty: false, partial: true),
                status: nil, open: { _ in }, retry: {}
            )
        }
        .preferredColorScheme(.dark)
    }
#endif
