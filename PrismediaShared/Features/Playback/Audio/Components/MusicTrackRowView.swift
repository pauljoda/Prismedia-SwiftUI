#if os(iOS) || os(macOS)
    import SwiftUI

    struct MusicTrackRowView: View {
        @Environment(\.artworkPrimaryAccent) private var artworkPrimaryAccent
        @Environment(\.artworkSecondaryText) private var artworkSecondaryText
        @Environment(PrismediaAppRouter.self) private var router
        @Environment(\.dynamicTypeSize) private var textSize
        let track: MusicTrack
        let fallbackNumber: Int
        var thumbnail: EntityThumbnail?
        var isSelected = false
        var playbackActive: Bool?
        var showsAlbum = true
        var isPlaylist = false
        let onPlay: () -> Void
        var onShuffle: (() -> Void)?
        let onAddToCollection: (() -> Void)?

        var body: some View {
            HStack(spacing: PrismediaSpacing.small) {
                Button(action: onPlay) {
                    HStack(spacing: PrismediaSpacing.medium) {
                        if isPlaylist {
                            MusicNowPlayingArtwork(track: track, cornerRadius: PrismediaRadius.badge)
                                .frame(width: PrismediaLayout.minimumHitTarget, height: PrismediaLayout.minimumHitTarget)
                                .overlay {
                                    if let playbackActive {
                                        Image(systemName: playbackActive ? "waveform" : "pause.fill")
                                            .foregroundStyle(PrismediaColor.onMedia)
                                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                                            .background(PrismediaColor.mediaOverlayGlassTint, in: .rect(cornerRadius: PrismediaRadius.badge))
                                            .accessibilityLabel(playbackActive ? "Now playing" : "Paused")
                                    }
                                }
                        } else if let thumbnail {
                            EntityThumbnailCardView(
                                item: thumbnail,
                                layout: .compact,
                                preferredWidth: PrismediaLayout.minimumHitTarget,
                                artworkPathOverride: track.artworkPath
                            )
                        } else if let playbackActive {
                            Image(systemName: playbackActive ? "waveform" : "pause.fill")
                                .foregroundStyle(artworkPrimaryAccent)
                                .frame(minWidth: PrismediaSpacing.extraExtraLarge, alignment: .trailing)
                                .accessibilityLabel(playbackActive ? "Now playing" : "Paused")
                        } else {
                            Text(String(track.trackNumber ?? fallbackNumber))
                                .font(.subheadline.monospacedDigit())
                                .foregroundStyle(isSelected ? artworkPrimaryAccent : artworkSecondaryText)
                                .frame(minWidth: PrismediaSpacing.extraExtraLarge, alignment: .trailing)
                        }
                        VStack(alignment: .leading, spacing: PrismediaSpacing.extraSmall) {
                            Text(track.title)
                                .font(.body.weight(playbackActive != nil || isSelected ? .bold : .medium))
                                .foregroundStyle(.primary)
                            trackMetadata
                            if textSize.isAccessibilitySize { duration }
                        }
                        .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                        if !textSize.isAccessibilitySize { duration }
                    }
                    .padding(.vertical, PrismediaSpacing.small)
                    .frame(maxWidth: .infinity, minHeight: PrismediaLayout.minimumHitTarget, alignment: .leading)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityHint("Plays this song")
                .accessibilityIdentifier("music.track.row.\(track.id.uuidString)")
                if let onShuffle {
                    MusicTrackActionsMenu(
                        track: track,
                        onNavigate: { router.open(link: $0) },
                        onAddToCollection: onAddToCollection,
                        onShuffle: onShuffle
                    )
                }
            }
            #if os(iOS)
                .swipeActions(edge: .trailing) {
                    if let onAddToCollection {
                        Button(action: onAddToCollection) {
                            Label("Add to Collection", systemImage: "folder.badge.plus")
                        }
                        .tint(artworkPrimaryAccent)
                    }
                }
            #endif
        }

        @ViewBuilder
        private var duration: some View {
            if let duration = track.duration {
                Text(MusicPresentation.clockTime(duration))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(artworkSecondaryText)
                    .fixedSize()
            }
        }

        @ViewBuilder
        private var trackMetadata: some View {
            let value = [track.artist, showsAlbum ? track.album : nil]
                .compactMap { $0 }
                .joined(separator: " · ")
            if !value.isEmpty {
                Text(value)
                    .font(.caption)
                    .foregroundStyle(artworkSecondaryText)
            }
        }
    }

    #if DEBUG
        #Preview("Music Track Row") {
            List {
                MusicTrackRowView(
                    track: MusicTrack(thumbnail: MusicCollectionPreviewLoader.track),
                    fallbackNumber: 1,
                    onPlay: {},
                    onAddToCollection: nil
                )
            }
        }
    #endif
#endif
