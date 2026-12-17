import SwiftUI

#if os(iOS) || os(macOS)
    struct IdentifyQueueRow: View {
        let item: AdministrativeIdentifyQueueItem

        var body: some View {
            HStack(spacing: PrismediaSpacing.medium) {
                Image(systemName: item.entityKind.thumbnailFallbackSystemImage)
                    .font(.title3)
                    .foregroundStyle(PrismediaColor.entityAccent(for: item.entityKind))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: PrismediaSpacing.extraSmall) {
                    Text(item.title)
                        .font(.headline)
                    if let proposed = item.proposal?.patch.title, proposed != item.title {
                        Label(proposed, systemImage: "arrow.right").font(.callout)
                    }
                    Text(context)
                        .font(.subheadline)
                        .foregroundStyle(PrismediaColor.textSecondary)
                    if item.isNsfw {
                        Label("NSFW", systemImage: "exclamationmark.triangle.fill")
                            .font(.caption)
                    }
                    if let error = item.error {
                        Text(error).font(.caption).foregroundStyle(PrismediaColor.destructive)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                if state.isReviewable {
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(PrismediaColor.textMuted)
                        .accessibilityHidden(true)
                }
            }
            .contentShape(.rect)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("identify.queue-row")
        }

        private var context: String {
            var parts = [item.cascadeRunning ? "Matching children" : state.label, item.entityKind.displayLabel]
            if let provider = item.provider ?? item.proposal?.provider { parts.append(provider) }
            if let confidence = item.proposal?.confidence {
                parts.append(confidence.formatted(.percent.precision(.fractionLength(0))))
            } else if !item.candidates.isEmpty {
                parts.append(item.candidates.count == 1 ? "1 match" : "\(item.candidates.count) matches")
            }
            return parts.joined(separator: " · ")
        }

        private var state: IdentifyQueueState { .init(rawServerValue: item.state) }
    }

    #if DEBUG
        #Preview("Queue Row · Proposal") {
            List { IdentifyQueueRow(item: IdentifyPreviewFixtures.reviewItem) }
        }

        #Preview("Queue Row · Error") {
            List { IdentifyQueueRow(item: IdentifyPreviewFixtures.errorItem) }
        }

        #Preview("Queue Row · Large Text") {
            List { IdentifyQueueRow(item: IdentifyPreviewFixtures.reviewItem) }
                .environment(\.dynamicTypeSize, .accessibility3)
        }
    #endif
#endif
