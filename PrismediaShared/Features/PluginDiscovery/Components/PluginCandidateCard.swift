import SwiftUI

#if os(iOS) || os(macOS)
    struct PluginCandidateCard: View {
        let candidate: AdministrativeEntitySearchCandidate
        let entityKind: String
        let isBestMatch: Bool
        let isActive: Bool
        let isDisabled: Bool
        var detail: String?
        let onActivate: () -> Void
        let onPreview: (() -> Void)?

        var body: some View {
            HStack(spacing: PrismediaSpacing.small) {
                Button(action: onActivate) {
                    VStack(alignment: .leading, spacing: PrismediaSpacing.small) {
                        HStack(alignment: .top, spacing: PrismediaSpacing.medium) {
                            EntityThumbnailCardView(
                                item: PluginCandidateThumbnailPolicy.thumbnail(
                                    for: candidate,
                                    entityKind: entityKind
                                ),
                                layout: .compact,
                                preferredWidth: 56
                            )
                            VStack(alignment: .leading, spacing: PrismediaSpacing.extraSmall) {
                                Text(candidate.title)
                                    .font(.headline)
                                    .foregroundStyle(PrismediaColor.textPrimary)
                                if !summary.isEmpty {
                                    Text(summary)
                                        .font(.subheadline)
                                        .foregroundStyle(PrismediaColor.textSecondary)
                                }
                                if let reason = matchReason {
                                    Text(reason)
                                        .font(.caption)
                                        .foregroundStyle(PrismediaColor.textMuted)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            if isActive {
                                ProgressView().controlSize(.small).accessibilityHidden(true)
                            } else {
                                Image(systemName: "chevron.right")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(PrismediaColor.textMuted)
                                    .accessibilityHidden(true)
                            }
                        }
                        if let overview = candidate.overview, !overview.isEmpty {
                            Text(overview)
                                .font(.callout)
                                .foregroundStyle(PrismediaColor.textSecondary)
                        }
                    }
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .disabled(isDisabled)
                .accessibilityLabel(accessibilityLabel)
                .accessibilityHint("Select this candidate for review.")
                .accessibilityValue(isActive ? "Opening review" : "")
                .accessibilityAddTraits(isActive ? .isSelected : [])

                if let onPreview, candidate.posterURL != nil {
                    Button(
                        "Preview artwork for \(candidate.title)",
                        systemImage: "photo.badge.magnifyingglass",
                        action: onPreview
                    )
                    .labelStyle(.iconOnly)
                    .disabled(isDisabled)
                }
            }
        }

        private var matchReason: String? {
            guard let reason = candidate.matchReason, !reason.isEmpty else { return nil }
            if let source = candidate.source, source.localizedCaseInsensitiveCompare(reason) == .orderedSame {
                return nil
            }
            return reason
        }

        private var accessibilityLabel: String {
            [candidate.title, summary, matchReason, candidate.overview]
                .compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: ", ")
        }

        private var summary: String {
            var parts: [String] = []
            if isBestMatch { parts.append("Best match") }
            if let year = candidate.year { parts.append(year.formatted(.number.grouping(.never))) }
            if let confidence = candidate.confidence { parts.append(confidenceLabel(confidence)) }
            if let detail, !detail.isEmpty { parts.append(detail) }
            if let source = candidate.source, !source.isEmpty { parts.append(source) }
            return parts.joined(separator: " · ")
        }

        private func confidenceLabel(_ confidence: Decimal) -> String {
            let value = NSDecimalNumber(decimal: confidence).doubleValue
            return value.formatted(.percent.precision(.fractionLength(0)))
        }
    }

    #if DEBUG
        #Preview("Plugin Candidate Card") {
            PreviewShell {
                PluginCandidateCard(
                    candidate: PluginSearchPreviewFixtures.candidates[0],
                    entityKind: "movie",
                    isBestMatch: true,
                    isActive: true,
                    isDisabled: false,
                    onActivate: {},
                    onPreview: {}
                )
                .padding()
            }
        }
    #endif
#endif
