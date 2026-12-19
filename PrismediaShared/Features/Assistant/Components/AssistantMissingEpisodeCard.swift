import SwiftUI

/// An episode the provider lists that the library does not have. It can be requested, never played.
struct AssistantMissingEpisodeCard: View {
    let episode: AssistantProviderEpisode
    let rank: Int
    let canRequest: Bool
    let requestWanted: (UUID) async throws -> Void
    let actions: AssistantChatActions
    @State private var requestState = RequestState.idle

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
                    .foregroundStyle(PrismediaColor.textMuted)
                VStack(alignment: .leading, spacing: PrismediaSpacing.extraExtraSmall) {
                    Text("\(episode.seriesTitle) · S\(String(format: "%02d", episode.seasonNumber))E\(String(format: "%02d", episode.episodeNumber))")
                        .font(PrismediaTypography.caption)
                        .foregroundStyle(PrismediaColor.textMuted)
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
            HStack(spacing: PrismediaSpacing.small) {
                Text(notOwnedLabel)
                    .font(PrismediaTypography.caption)
                    .foregroundStyle(PrismediaColor.textMuted)
                Spacer(minLength: 0)
                if canRequest { requestControl }
            }
            if case .failed(let message) = requestState {
                Text(message)
                    .font(PrismediaTypography.caption)
                    .foregroundStyle(PrismediaColor.destructive)
            }
        }
        .padding(PrismediaSpacing.medium)
        .overlay {
            RoundedRectangle(cornerRadius: PrismediaRadius.card)
                .strokeBorder(PrismediaColor.borderSubtle, style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
        }
    }

    @ViewBuilder
    private var requestControl: some View {
        if requestState == .sent {
            Label("Requested", systemImage: "checkmark")
                .font(PrismediaTypography.caption)
                .foregroundStyle(PrismediaColor.textSecondary)
        } else if let entityID = episode.localEntityId {
            PrismediaButton(String(localized: "Request"), systemImage: "arrow.down.circle", isLoading: requestState == .sending) {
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
            PrismediaButton(String(localized: "Request Season"), systemImage: "arrow.down.circle") {
                actions.requestSeason(episode.request)
            }
        }
    }

    private var notOwnedLabel: String {
        guard let aired = episode.airDate, !aired.isEmpty else { return String(localized: "Not in your library") }
        return String(localized: "Not in your library · \(aired)")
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
