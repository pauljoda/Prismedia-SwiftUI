import SwiftUI

/// Keeps episode details and direct playback available as separate tap targets.
struct IOSEpisodeRow: View {
    @Environment(PrismediaAppRouter.self) private var router
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let item: EntityThumbnail
    let onPlay: () -> Void

    var body: some View {
        HStack(spacing: PrismediaSpacing.small) {
            Button {
                router.open(entity: item, intent: .detail)
            } label: {
                let layout = dynamicTypeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: PrismediaSpacing.small))
                    : AnyLayout(HStackLayout(spacing: PrismediaSpacing.medium))
                layout {
                    EntityThumbnailCardView(item: item, layout: .compact, preferredWidth: 96)
                        .allowsHitTesting(false)
                    VStack(alignment: .leading, spacing: PrismediaSpacing.extraSmall) {
                        Text(item.displayTitle)
                            .font(.body.weight(.medium))
                            .foregroundStyle(PrismediaColor.textPrimary)
                            .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 2)
                        if !metadata.isEmpty {
                            Text(metadata)
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(PrismediaColor.textSecondary)
                        }
                    }
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityHint("Opens episode details")

            if item.hasSourceMedia {
                PrismediaButton(
                    actionTitle,
                    systemImage: item.isFinished ? "arrow.counterclockwise" : "play.fill",
                    form: .compactIcon,
                    action: onPlay
                )
                .frame(minWidth: PrismediaLayout.minimumHitTarget, minHeight: PrismediaLayout.minimumHitTarget)
                .contentShape(.rect)
                .accessibilityLabel("\(actionTitle) \(item.displayTitle)")
                .accessibilityIdentifier("entity-detail.episode.play.\(item.id.uuidString)")
            }
        }
        .padding(.vertical, PrismediaSpacing.extraSmall)
    }

    private var actionTitle: String {
        if item.isFinished { return "Play Again" }
        return (item.resumeSeconds ?? 0) > 0 ? "Resume" : "Play"
    }

    private var metadata: String {
        let number = item.sharedEpisodePositionLabel ?? item.sortOrder.map { "E\($0)" }
        let duration = item.durationSeconds.map(VideoPlaybackPresentation.clockTime)
            ?? item.meta.first { $0.icon == PrismediaContractCodes.ThumbnailMetaIcon.duration }?.label
        let position: String?
        if item.isFinished {
            position = "Watched"
        } else if let resume = item.resumeSeconds, resume > 0 {
            position = VideoPlaybackPresentation.clockTime(resume)
        } else {
            position = nil
        }
        let timing = [position, duration].compactMap { $0 }.joined(separator: item.isFinished ? " · " : " / ")
        return [number, timing.isEmpty ? nil : timing].compactMap { $0 }.joined(separator: " · ")
    }
}
