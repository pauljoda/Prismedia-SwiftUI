#if os(iOS) || os(macOS) || os(tvOS)
    import SwiftUI

    struct MusicNowPlayingQueueTrackRow: View {
        @Environment(\.dynamicTypeSize) private var textSize
        let track: MusicTrack
        /// Title shown for the row: a chapter's, else the file's.
        var title: String?
        var showsDuration = true

        var body: some View {
            HStack(spacing: PrismediaSpacing.medium) {
                MusicNowPlayingArtwork(
                    track: track,
                    cornerRadius: PrismediaRadius.badge
                )
                .frame(width: PrismediaLayout.minimumHitTarget, height: PrismediaLayout.minimumHitTarget)
                .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: PrismediaSpacing.extraExtraSmall) {
                    Text(title ?? track.title)
                        .font(.body.weight(.medium))
                    Text(MusicPresentation.artist(track.artist))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    if textSize.isAccessibilitySize { duration }
                }
                .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                if !textSize.isAccessibilitySize { duration }
            }
            .padding(.vertical, PrismediaSpacing.extraSmall)
            .frame(maxWidth: .infinity, minHeight: PrismediaLayout.minimumHitTarget, alignment: .leading)
            .accessibilityElement(children: .combine)
        }

        @ViewBuilder
        private var duration: some View {
            if showsDuration, let seconds = track.duration, seconds.isFinite, seconds > 0 {
                Text(MusicPresentation.clockTime(seconds))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .fixedSize()
            }
        }
    }

    #if DEBUG
        #Preview("Queue Track Row") {
            MusicNowPlayingQueueTrackRow(track: MusicPreviewData.tracks[0])
                .environment(PrismediaPreviewData.model(signedIn: true))
                .padding()
                .background(PrismediaBackdrop())
        }
    #endif
#endif
