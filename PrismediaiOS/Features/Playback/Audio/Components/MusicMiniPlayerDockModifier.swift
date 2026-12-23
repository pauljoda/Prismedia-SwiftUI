#if os(iOS)
    import SwiftUI

    /// Floats the regular-width mini player over the bottom of a page. The bar is part of the
    /// page's bottom safe area, so a list scrolls its last rows clear of it, and it stays
    /// beside the sidebar when the page is a split view's detail column.
    struct MusicMiniPlayerDockModifier: ViewModifier {
        @Environment(\.accessibilityReduceMotion) private var reduceMotion
        @Environment(\.musicMiniPlayerVisibility) private var visibility
        @Environment(\.musicNowPlayingLink) private var nowPlaying
        @Environment(MusicPlayerController.self) private var controller
        @Environment(MusicPlaybackComposition.self) private var playback
        /// True while the bar expands out of the floating artwork: it fades in
        /// around the artwork flying back instead of sliding up from the bottom.
        @State private var expandsFromArtwork = false
        @Namespace private var artworkNamespace

        let isEnabled: Bool

        func body(content: Content) -> some View {
            content
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    if showsPlayer, let visibility, let nowPlaying, !visibility.isCollapsed {
                        bar(nowPlaying)
                            .transition(
                                expandsFromArtwork
                                    ? .opacity
                                    : .move(edge: .bottom).combined(with: .opacity)
                            )
                    }
                }
                // The collapsed artwork floats in a corner and reserves no space.
                // The bar's artwork flies into it, so it appears without a
                // transition, and it fades out only so the bar's artwork has a
                // source to fly back from.
                .overlay(alignment: visibility?.collapsedEdge == .leading ? .bottomLeading : .bottomTrailing) {
                    if showsPlayer, let visibility, visibility.isCollapsed {
                        IPadMusicMiniPlayerBubble(
                            edge: Bindable(visibility).collapsedEdge,
                            artworkNamespace: artworkNamespace,
                            artworkPalette: playback.artworkPalette,
                            onExpand: { setCollapsed(false) }
                        )
                        .transition(.asymmetric(insertion: .identity, removal: .opacity))
                    }
                }
                .animation(reduceMotion ? nil : .snappy, value: showsPlayer)
        }

        private var showsPlayer: Bool {
            isEnabled && visibility?.shows(controller.currentTrack) == true
        }

        private func bar(_ nowPlaying: MusicNowPlayingLink) -> some View {
            IPadMusicMiniPlayerView(
                engine: playback.engine,
                artworkPalette: Bindable(playback).artworkPalette,
                artworkNamespace: artworkNamespace,
                showNowPlaying: nowPlaying.present,
                minimize: { setCollapsed(true) }
            )
            .matchedTransitionSource(id: nowPlaying.transitionID, in: nowPlaying.transitionNamespace)
        }

        /// Animated so the artwork moves between the bar and the corner as one piece.
        private func setCollapsed(_ isCollapsed: Bool) {
            expandsFromArtwork = !isCollapsed
            withAnimation(reduceMotion ? nil : .snappy(duration: 0.45, extraBounce: 0.04)) {
                visibility?.isCollapsed = isCollapsed
            } completion: {
                expandsFromArtwork = false
            }
        }
    }

    extension View {
        /// Docks the regular-width mini player over this page. Compact width shows it with the tab bar.
        func musicMiniPlayerDock(isEnabled: Bool = true) -> some View {
            modifier(MusicMiniPlayerDockModifier(isEnabled: isEnabled))
        }
    }
#endif
