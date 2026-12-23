import SwiftUI

/// Covers always fit inside the artwork frame. Only a supplied landscape can fill the banner.
struct DashboardActivityArtwork: View {
    let item: EntityThumbnail
    let height: CGFloat

    var body: some View {
        RemotePosterImage(
            path: item.coverURL ?? item.bestCoverPath,
            previewPath: item.bestCoverPath,
            fallbackSeed: item.title,
            systemImage: item.kind.thumbnailFallbackSystemImage,
            contentMode: .fit,
            imageCornerRadius: PrismediaRadius.badge,
            maxPixelSize: 600
        )
        .environment(\.prismediaPaper, .paper(for: item.kind))
        .frame(width: height * min(item.kind.thumbnailAspectRatio, 1), height: height)
        .accessibilityHidden(true)
    }
}

#if DEBUG
    #Preview("Portrait artwork") {
        PreviewShell(signedIn: true) {
            DashboardActivityArtwork(item: PrismediaPreviewData.book, height: 190)
        }
    }
#endif
