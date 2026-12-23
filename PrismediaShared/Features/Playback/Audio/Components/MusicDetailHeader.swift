#if os(iOS) || os(macOS)
    import SwiftUI

    /// The artwork and the action row move together as the detail pane changes.
    struct MusicDetailHeader: View {
        @Environment(\.dynamicTypeSize) private var textSize
        @Environment(\.artworkSecondaryText) private var secondary
        @Environment(\.artworkPrimaryAccent) private var accent

        let kind: String
        let title: String
        let subtitle: String?
        let facts: String
        let artworkPath: String?
        var previewPath: String?
        var portrait = false
        var loadingMode: MusicQueueStartMode?
        let disabled: Bool
        let identifier: String
        var activePlayer: MusicPlayerController?
        let play: (MusicQueueStartMode) -> Void

        var body: some View {
            ViewThatFits(in: .horizontal) {
                if !textSize.isAccessibilitySize {
                    HStack(spacing: PrismediaSpacing.extraExtraLarge) {
                        artwork.frame(width: 184, height: 184)
                        VStack(alignment: .leading, spacing: PrismediaSpacing.large) {
                            information
                            buttons
                        }
                        .frame(idealWidth: 280, maxWidth: .infinity, alignment: .leading)
                    }
                }
                VStack(alignment: .leading, spacing: PrismediaSpacing.large) {
                    let layout = textSize.isAccessibilitySize
                        ? AnyLayout(VStackLayout(alignment: .leading, spacing: PrismediaSpacing.large))
                        : AnyLayout(HStackLayout(spacing: PrismediaSpacing.large))
                    layout {
                        artwork.frame(width: 112, height: 112)
                        information
                    }
                    buttons
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }

        private var artwork: some View {
            EntityThumbnailArtworkFrame(aspectRatio: 1) {
                RemotePosterImage(
                    path: artworkPath, previewPath: previewPath,
                    fallbackSeed: title, systemImage: portrait ? "music.mic" : "music.note"
                )
                .environment(\.prismediaPaper, .paper(for: portrait ? .musicArtist : .audioLibrary))
            }
            .clipShape(.rect(cornerRadius: portrait ? PrismediaRadius.panel : PrismediaRadius.control))
        }

        private var information: some View {
            VStack(alignment: .leading, spacing: PrismediaSpacing.extraSmall) {
                Text(kind)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(secondary)
                Text(title).font(.title.bold())
                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle).font(.headline)
                }
                if !facts.isEmpty {
                    Text(facts).font(.subheadline.monospacedDigit()).foregroundStyle(secondary)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
        }

        private var buttons: some View {
            MusicPlaybackButtons(
                loadingMode: loadingMode,
                isDisabled: disabled,
                identifier: identifier,
                primaryTint: accent,
                activePlayer: activePlayer,
                action: play
            )
        }
    }

    #if DEBUG
        #Preview("Music header") {
            MusicDetailHeader(
                kind: "Album", title: "The Long Way Home", subtitle: "The Satellites",
                facts: "2026 · 12 songs · 48:20", artworkPath: nil, disabled: false,
                identifier: "music.album"
            ) { _ in }.padding()
        }
    #endif
#endif
