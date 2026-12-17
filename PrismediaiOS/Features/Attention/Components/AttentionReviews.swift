#if os(iOS)
    import SwiftUI

    struct AttentionReviews: View {
        let work: AttentionWork
        let previews: [EntityThumbnail]
        let open: (AttentionAction) -> Void

        var body: some View {
            Section("Pending reviews") {
                if work.matches.count > 0 {
                    AttentionRow(
                        title: "Metadata matches", symbol: "doc.viewfinder",
                        count: work.matches.count, subtitle: "Compare the suggested details"
                    ) { open(.identify(work.matches.previewIds.first)) }
                    samples(for: work.matches)
                }
                if work.identifyErrors.count > 0 {
                    AttentionRow(
                        title: "Failed identifications", symbol: "exclamationmark.magnifyingglass",
                        count: work.identifyErrors.count, subtitle: "Review the provider and search"
                    ) { open(.identify(work.identifyErrors.previewIds.first)) }
                    samples(for: work.identifyErrors)
                }
                if work.manualImports.count > 0 {
                    AttentionRow(
                        title: "Manual imports", symbol: "tray.and.arrow.down",
                        count: work.manualImports.count, subtitle: "Choose which files to import"
                    ) { open(.download(work.manualImports.previewIds.first)) }
                }
                if work.failedDownloads.count > 0 {
                    AttentionRow(
                        title: "Failed downloads", symbol: "arrow.down.circle",
                        count: work.failedDownloads.count, subtitle: "Check what went wrong"
                    ) { open(.download(work.failedDownloads.previewIds.first)) }
                }
            }
        }

        @ViewBuilder private func samples(for queue: AttentionQueue) -> some View {
            let items = queue.previewIds.compactMap { id in previews.first { $0.id == id } }
            ForEach(items) { item in
                Button { open(.identify(item.id)) } label: {
                    HStack(spacing: PrismediaSpacing.medium) {
                        DashboardActivityArtwork(item: item, height: PrismediaLayout.minimumHitTarget)
                        VStack(alignment: .leading, spacing: PrismediaSpacing.extraSmall) {
                            Text(item.title).font(.subheadline.weight(.medium))
                            Text(item.kind.displayLabel).font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.tertiary)
                            .accessibilityHidden(true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityHint("Open in Identify")
            }
        }
    }

    #Preview("Pending reviews") {
        List {
            AttentionReviews(
                work: .init(
                    matches: .init(count: 5, previewIds: []), identifyErrors: .init(count: 0, previewIds: []),
                    manualImports: .init(count: 1, previewIds: []), failedDownloads: .init(count: 3, previewIds: [])
                ),
                previews: [], open: { _ in }
            )
        }
        .preferredColorScheme(.dark)
    }
#endif
