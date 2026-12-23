#if os(iOS) || os(macOS)
    import SwiftUI

    struct MusicNowPlayingPlayerView: View {
        #if os(iOS)
            @Environment(\.horizontalSizeClass) private var horizontalSizeClass
        #endif
        @Environment(\.dynamicTypeSize) private var dynamicTypeSize
        let track: MusicTrack
        /// Title of the entry playing: its chapter, else the file.
        let title: String
        let artworkNamespace: Namespace.ID
        let artworkIsSource: Bool
        let artworkAspectRatio: Double
        let artworkFallbackSeed: String
        let artworkSystemImage: String
        let isActive: Bool
        let onNavigate: (EntityLink) -> Void
        let onAddToCollection: (() -> Void)?

        init(
            track: MusicTrack,
            title: String? = nil,
            artworkNamespace: Namespace.ID,
            artworkIsSource: Bool = true,
            artworkAspectRatio: Double = 1,
            artworkFallbackSeed: String? = nil,
            artworkSystemImage: String = "music.note",
            isActive: Bool,
            onNavigate: @escaping (EntityLink) -> Void,
            onAddToCollection: (() -> Void)?
        ) {
            self.track = track
            self.title = title ?? track.title
            self.artworkNamespace = artworkNamespace
            self.artworkIsSource = artworkIsSource
            self.artworkAspectRatio = artworkAspectRatio
            self.artworkFallbackSeed = artworkFallbackSeed ?? track.album ?? track.title
            self.artworkSystemImage = artworkSystemImage
            self.isActive = isActive
            self.onNavigate = onNavigate
            self.onAddToCollection = onAddToCollection
        }

        var body: some View {
            VStack(spacing: PrismediaSpacing.extraExtraLarge) {
                // The artwork takes no gestures, so a swipe down from it dismisses Now
                // Playing. The control bar's queue button shows the queue.
                Color.clear
                    .aspectRatio(artworkAspectRatio, contentMode: .fit)
                    .overlay {
                        if isActive {
                            MusicNowPlayingArtwork(
                                track: track,
                                aspectRatio: artworkAspectRatio,
                                fallbackSeed: artworkFallbackSeed,
                                systemImage: artworkSystemImage
                            )
                            .matchedGeometryEffect(
                                id: "music.now-playing.artwork.\(track.id.uuidString)",
                                in: artworkNamespace,
                                properties: .frame,
                                anchor: .center,
                                isSource: artworkIsSource
                            )
                            .zIndex(1)
                            .shadow(color: .black.opacity(0.4), radius: 24, y: 16)
                        }
                    }
                    .padding(.horizontal, PrismediaSpacing.section)
                    .frame(maxWidth: .infinity, maxHeight: artworkContainerHeight)
                    .accessibilityHidden(true)

                metadata
                    .ignoresSafeArea(.container, edges: metadataBleed)
                    .layoutPriority(1)
                    .opacity(isActive ? 1 : 0)
                    .padding(.bottom, PrismediaSpacing.small)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
        }

        private var metadata: some View {
            HStack(spacing: PrismediaSpacing.medium) {
                VStack(alignment: .leading, spacing: PrismediaSpacing.extraSmall) {
                    Text(title)
                        .font(.title2.bold())
                    let subtitle = [track.artist, track.album].compactMap { $0 }.joined(separator: " · ")
                    if !subtitle.isEmpty {
                        Text(subtitle)
                            .font(.body)
                            .foregroundStyle(PrismediaColor.onMedia.opacity(0.76))
                    }
                }
                Spacer(minLength: 0)
                MusicTrackActionsMenu(
                    track: track,
                    onNavigate: onNavigate,
                    onAddToCollection: onAddToCollection
                )
            }
            .font(.body.weight(.semibold))
            .padding(.horizontal, PrismediaSpacing.section)
        }

        /// Lines the title up with the controls below, past a side bar that only the artwork has to clear.
        /// A title in the largest text sizes, or in a pane of its own, reaches up beside that bar.
        private var metadataBleed: Edge.Set {
            #if os(iOS)
                horizontalSizeClass == .regular || dynamicTypeSize.isAccessibilitySize ? [] : .horizontal
            #else
                []
            #endif
        }

        // With a dedicated pane, center the cover and its title as one group.
        // Compact players keep the title beside the timeline.
        private var artworkContainerHeight: CGFloat? {
            #if os(iOS)
                horizontalSizeClass == .regular ? nil : .infinity
            #else
                .infinity
            #endif
        }
    }

    #if DEBUG
        #Preview("Now Playing Player") {
            @Previewable @Namespace var artworkNamespace
            MusicNowPlayingPlayerView(
                track: MusicPreviewData.tracks[0],
                artworkNamespace: artworkNamespace,
                isActive: true,
                onNavigate: { _ in },
                onAddToCollection: {}
            )
            .environment(PrismediaPreviewData.model(signedIn: true))
            .background(PrismediaBackdrop())
        }
    #endif
#endif
