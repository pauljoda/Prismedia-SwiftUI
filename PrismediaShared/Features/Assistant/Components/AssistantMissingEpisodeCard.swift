import SwiftUI

/// An episode the provider lists that the library does not have. It can be requested, never played.
struct AssistantMissingEpisodeCard: View {
    let episode: AssistantProviderEpisode
    let rank: Int
    let canRequest: Bool
    let requestWanted: (UUID) async throws -> Void
    let actions: AssistantChatActions
    @State private var requestState = RequestState.idle

    private var accent: Color {
        PrismediaColor.entityAccent(for: EntityKind(rawValue: PrismediaContractCodes.EntityKind.videoEpisode))
    }

    private enum RequestState: Equatable {
        case idle
        case sending
        case sent
        case failed(String)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: PrismediaSpacing.small) {
            HStack(alignment: .top, spacing: PrismediaSpacing.medium) {
                Text("\(rank)")
                    .font(PrismediaTypography.numericCaption)
                    .foregroundStyle(accent.mix(with: PrismediaColor.onMedia, by: 0.35))
                VStack(alignment: .leading, spacing: PrismediaSpacing.extraExtraSmall) {
                    Text("\(episode.seriesTitle) · S\(String(format: "%02d", episode.seasonNumber))E\(String(format: "%02d", episode.episodeNumber))")
                        .font(PrismediaTypography.caption)
                        .foregroundStyle(PrismediaColor.textSecondary)
                        .lineLimit(1)
                    Text(episode.title)
                        .font(PrismediaTypography.cardTitle)
                        .foregroundStyle(PrismediaColor.textPrimary)
                        .lineLimit(2)
                    if let overview = episode.overview {
                        Text(overview)
                            .font(PrismediaTypography.metadata)
                            .foregroundStyle(PrismediaColor.textSecondary)
                            .lineLimit(3)
                    }
                }
            }
            if canRequest {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: PrismediaSpacing.small) {
                        availability.fixedSize()
                        Spacer(minLength: 0)
                        requestControl.fixedSize()
                    }
                    VStack(alignment: .leading, spacing: PrismediaSpacing.small) {
                        availability
                        requestControl
                    }
                }
            } else {
                availability
            }
            if case .failed(let message) = requestState {
                Text(message)
                    .font(PrismediaTypography.caption)
                    .foregroundStyle(PrismediaColor.destructive)
            }
        }
        .padding(PrismediaSpacing.medium)
        .background {
            RoundedRectangle(cornerRadius: PrismediaRadius.control)
                .fill(PrismediaColor.groupedContentBackground)
                .overlay {
                    RoundedRectangle(cornerRadius: PrismediaRadius.control)
                        .fill(LinearGradient(colors: [accent.opacity(0.24), accent.opacity(0.03)],
                                             startPoint: .topLeading, endPoint: .bottomTrailing))
                }
        }
    }

    private var availability: some View {
        VStack(alignment: .leading, spacing: PrismediaSpacing.extraExtraSmall) {
            Text("Not in your library")
                .font(PrismediaTypography.captionEmphasized)
                .foregroundStyle(accent.mix(with: PrismediaColor.onMedia, by: 0.45))
            if let aired = episode.airDate, !aired.isEmpty {
                Text(verbatim: aired)
                    .font(PrismediaTypography.numericCaption)
                    .foregroundStyle(PrismediaColor.textSecondary)
            }
        }
    }

    @ViewBuilder
    private var requestControl: some View {
        if requestState == .sent {
            Label("Requested", systemImage: "checkmark")
                .font(PrismediaTypography.caption)
                .foregroundStyle(PrismediaColor.success)
        } else if let entityID = episode.localEntityId {
            PrismediaButton(String(localized: "Request"), systemImage: "arrow.down", form: .inlineAction, isLoading: requestState == .sending) {
                requestState = .sending
                Task {
                    do {
                        try await requestWanted(entityID)
                        requestState = .sent
                    } catch {
                        requestState = .failed(String(localized: "Could not request this episode."))
                    }
                }
            }
        } else {
            PrismediaButton(String(localized: "Request Season"), systemImage: "arrow.down", form: .inlineAction) {
                actions.requestSeason(episode.request)
            }
        }
    }
}

#if DEBUG
    #Preview("Missing episode") {
        AssistantMissingEpisodeCard(
            episode: AssistantPreviewFixtures.missingEpisode, rank: 1, canRequest: true,
            requestWanted: { _ in }, actions: .inert
        )
        .padding()
        .preferredColorScheme(.dark)
    }
#endif
