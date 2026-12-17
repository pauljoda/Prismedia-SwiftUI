import SwiftUI

#if os(iOS) || os(macOS)
    struct MetadataProposalHeaderView: View {
        let proposal: AdministrativeEntityMetadataProposal
        var subtitle: String?
        var fallbackArtworkPath: String?

        var body: some View {
            HStack(alignment: .top, spacing: PrismediaSpacing.large) {
                EntityThumbnailCardView(
                    item: MetadataReviewThumbnailPolicy.thumbnail(
                        for: proposal,
                        fallbackArtworkPath: fallbackArtworkPath
                    ),
                    layout: .compact,
                    preferredWidth: 64
                )

                VStack(alignment: .leading, spacing: PrismediaSpacing.extraSmall) {
                    Text(proposal.patch.title ?? "Untitled Proposal")
                        .font(.title2.weight(.semibold))
                        .foregroundStyle(PrismediaColor.textPrimary)
                    if let confidence = proposal.confidence {
                        Text("\(proposal.provider) · \(confidence.formatted(.percent.precision(.fractionLength(0)))) match")
                    } else {
                        Text(proposal.provider)
                    }
                    if let matchReason = proposal.matchReason, !matchReason.isEmpty {
                        Text(matchReason)
                    }
                    if let subtitle, !subtitle.isEmpty {
                        Text(subtitle).textSelection(.enabled)
                    }
                }
                .font(.subheadline)
                .foregroundStyle(PrismediaColor.textSecondary)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .accessibilityElement(children: .combine)
        }
    }

    #if DEBUG
        #Preview("Proposal Header") {
            PreviewShell {
                MetadataProposalHeaderView(
                    proposal: MetadataReviewPreviewFixtures.proposal,
                    subtitle: "tmdb:329865"
                )
                .padding()
            }
        }
    #endif
#endif
