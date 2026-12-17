#if os(iOS)
    import SwiftUI

    /// Show work beside storage and housekeeping when there is room for both.
    struct AttentionOverview: View {
        @Environment(\.horizontalSizeClass) private var width
        let report: AttentionReport
        let previews: [EntityThumbnail]
        let retries: AttentionScanSession
        let open: (AttentionAction) -> Void
        let retry: (AttentionStorageIssue) -> Void
        let refresh: () -> Void

        var body: some View {
            Group {
                if width == .regular, report.hasReviews, report.hasWarnings || report.hasCleanup {
                    PrismediaArrangedPanes {
                        List { checks; cleanup }
                            .padding(.trailing, PrismediaSpacing.small)
                    } secondary: {
                        List { reviews }
                            .padding(.leading, PrismediaSpacing.small)
                    }
                } else {
                    List { checks; reviews; cleanup }
                }
            }
            .listStyle(.insetGrouped)
            .listSectionSpacing(.compact)
            .scrollContentBackground(.hidden)
            .environment(\.defaultMinListRowHeight, PrismediaLayout.minimumHitTarget)
            .accessibilityIdentifier("attention.overview")
        }

        @ViewBuilder private var checks: some View {
            if !report.unavailable.isEmpty {
                Section {
                    VStack(alignment: .leading, spacing: PrismediaSpacing.small) {
                        Label("Some checks didn’t finish", systemImage: "exclamationmark.triangle")
                            .font(.headline)
                        Text(report.unavailable.formatted(.list(type: .and)))
                            .font(.subheadline).foregroundStyle(.secondary)
                        PrismediaButton(String(localized: "Try Again"), systemImage: "arrow.clockwise",
                                        action: refresh)
                            .disabled(retries.isRequesting)
                    }
                    .labelStyle(.titleAndIcon)
                    .padding(.vertical, PrismediaSpacing.small)
                }
            }
            if let issues = report.issues, !issues.isEmpty {
                Section("Storage") {
                    ForEach(issues) { issue in
                        AttentionStorageRow(issue: issue, status: retries.statuses[issue.id], open: open) {
                            retry(issue)
                        }
                    }
                    DisclosureGroup("What happens when I rescan?") {
                        Text("Retry Scan checks the folder again and keeps missing items in the catalog.")
                        Text("Full Rescan removes missing entries. An empty folder can clear the entire library.")
                    }
                    .font(.subheadline)
                }
            }
            if !report.hasWarnings && !report.hasReviews {
                HStack(spacing: PrismediaSpacing.medium) {
                    Image(systemName: "checkmark.circle")
                        .font(.title2)
                        .foregroundStyle(PrismediaColor.success)
                    VStack(alignment: .leading, spacing: PrismediaSpacing.extraSmall) {
                        Text("All caught up").font(.headline)
                        Text("No storage issues or pending reviews.")
                            .font(.subheadline).foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, PrismediaSpacing.small)
                .accessibilityElement(children: .combine)
            }
        }

        @ViewBuilder private var reviews: some View {
            if report.hasReviews, let work = report.work {
                AttentionReviews(work: work, previews: previews, open: open)
            }
        }

        @ViewBuilder private var cleanup: some View {
            if report.hasCleanup {
                Section("Optional cleanup") {
                    if let count = report.unorganized, count > 0 {
                        AttentionRow(title: "Unorganized items", symbol: "folder", count: count) {
                            open(.unorganized)
                        }
                    }
                    if let count = report.photos?[.duplicates], count > 0 {
                        AttentionRow(title: "Duplicate groups", symbol: PhotoReviewList.duplicates.symbol,
                                     count: count) {
                            open(.photos(.duplicates))
                        }
                    }
                    if let count = report.photos?[.untagged], count > 0 {
                        AttentionRow(title: "Untagged photos", symbol: PhotoReviewList.untagged.symbol,
                                     count: count) {
                            open(.photos(.untagged))
                        }
                    }
                }
            }
        }
    }

    #Preview("Quiet library") {
        let empty = AttentionQueue(count: 0, previewIds: [])
        AttentionOverview(
            report: .init(issues: [], work: .init(matches: empty, identifyErrors: empty, manualImports: empty,
                                                 failedDownloads: empty), unorganized: 0, photos: .init()),
            previews: [], retries: .init(), open: { _ in }, retry: { _ in }, refresh: {}
        )
        .preferredColorScheme(.dark)
    }

    #Preview("Incomplete checks") {
        AttentionOverview(
            report: .init(issues: nil, work: nil, unorganized: 4, photos: .init([.duplicates: 2])),
            previews: [], retries: .init(), open: { _ in }, retry: { _ in }, refresh: {}
        )
        .dynamicTypeSize(.accessibility1)
    }
#endif
