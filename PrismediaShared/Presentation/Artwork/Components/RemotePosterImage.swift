import SwiftUI

public struct RemotePosterImage: View {
    @Environment(PrismediaAppEnvironment.self) private var environment
    @Environment(\.prismediaPaper) private var paper
    @State private var artworkImage: Image?
    @State private var displayedURL: URL?
    let path: String?
    let previewPath: String?
    let fallbackSeed: String
    let systemImage: String
    let fallbackSymbolAlignment: Alignment
    let contentMode: ContentMode
    let imageCornerRadius: CGFloat
    let retainsCurrentImageWhileLoading: Bool
    let maxPixelSize: Int

    public init(
        path: String?,
        previewPath: String? = nil,
        fallbackSeed: String = "Prismedia",
        systemImage: String = "photo",
        fallbackSymbolAlignment: Alignment = .center,
        contentMode: ContentMode = .fill,
        imageCornerRadius: CGFloat = 0,
        retainsCurrentImageWhileLoading: Bool = false,
        maxPixelSize: Int = 2_048
    ) {
        self.path = path
        self.previewPath = previewPath
        self.fallbackSeed = fallbackSeed
        self.systemImage = systemImage
        self.fallbackSymbolAlignment = fallbackSymbolAlignment
        self.contentMode = contentMode
        self.imageCornerRadius = imageCornerRadius
        self.retainsCurrentImageWhileLoading = retainsCurrentImageWhileLoading
        self.maxPixelSize = max(1, maxPixelSize)
    }

    public var body: some View {
        Group {
            if let artworkImage {
                remoteImage(artworkImage)
            } else {
                placeholder
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipped()
        .task(id: artworkRequestID) {
            let validURLs = [artworkURL, previewArtworkURL].compactMap { $0 }
            guard !validURLs.isEmpty else {
                artworkImage = nil
                displayedURL = nil
                return
            }
            if let displayedURL,
                !validURLs.contains(displayedURL),
                !retainsCurrentImageWhileLoading
            {
                artworkImage = nil
                self.displayedURL = nil
            }

            if artworkImage == nil,
                let previewArtworkURL,
                let previewImage = await loadImage(for: previewArtworkURL)
            {
                guard !Task.isCancelled else { return }
                artworkImage = previewImage
                displayedURL = previewArtworkURL
            }

            guard let artworkURL, displayedURL != artworkURL else { return }
            guard let loadedImage = await loadImage(for: artworkURL) else { return }
            guard !Task.isCancelled else { return }
            artworkImage = loadedImage
            displayedURL = artworkURL
        }
    }

    private var artworkURL: URL? {
        environment.client?.assetURL(for: path)
    }

    private var previewArtworkURL: URL? {
        environment.client?.assetURL(for: previewPath)
    }

    private var artworkRequestID: String {
        "\(artworkURL?.absoluteString ?? "")|\(previewArtworkURL?.absoluteString ?? "")|\(maxPixelSize)"
    }

    @ViewBuilder
    private func remoteImage(_ image: Image) -> some View {
        if contentMode == .fit {
            image
                .resizable()
                .scaledToFit()
                .clipShape(.rect(cornerRadius: imageCornerRadius, style: .continuous))
        } else {
            image
                .resizable()
                .scaledToFill()
                .clipShape(.rect(cornerRadius: imageCornerRadius, style: .continuous))
        }
    }

    private func loadImage(for url: URL) async -> Image? {
        let decoded: CGImage
        if let cached = environment.artworkLoader.cachedImage(
            for: url,
            maxPixelSize: maxPixelSize
        ) {
            decoded = cached
        } else {
            guard
                let loaded = try? await environment.artworkLoader.image(
                    for: url,
                    maxPixelSize: maxPixelSize
                )
            else {
                return nil
            }
            decoded = loaded
        }
        return Image(decorative: decoded, scale: 1, orientation: .up)
    }

    private var placeholder: some View {
        GeometryReader { geometry in
            ZStack(alignment: fallbackSymbolAlignment) {
                PrismediaPaperFan(
                    paper: paper,
                    start: fallbackStart,
                    ground: paper.name == nil ? PrismediaPaper.neutral.deep : nil
                )

                Image(systemName: systemImage)
                    .resizable()
                    .scaledToFit()
                    .frame(
                        width: fallbackSymbolWidth(in: geometry.size),
                        height: fallbackSymbolHeight(in: geometry.size)
                    )
                    .foregroundStyle(PrismediaColor.onMedia.opacity(0.85))
                    .symbolRenderingMode(.hierarchical)
                    .shadow(color: .black.opacity(0.35), radius: 3, y: 1)
                    .padding(fallbackSymbolAlignment == .center ? 0 : PrismediaSpacing.medium)
                    .accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .clipShape(.rect(cornerRadius: imageCornerRadius, style: .continuous))
    }

    private func fallbackSymbolWidth(in size: CGSize) -> CGFloat {
        min(48, max(1, size.width * 0.62))
    }

    private func fallbackSymbolHeight(in size: CGSize) -> CGFloat {
        min(48, max(1, size.height * 0.62))
    }

    /// Moves the fold a little from title to title so a page of missing artwork is not one repeated picture.
    /// The whole prism opens further in, from a neutral sheet that keeps a title over it readable.
    private var fallbackStart: CGFloat {
        (paper.name == nil ? 0.16 : -0.24) + CGFloat(StableStringHash.paletteIndex(for: fallbackSeed, paletteCount: 4)) * 0.06
    }
}

#if DEBUG
    #Preview("Remote Artwork Placeholder") {
        PreviewShell {
            VStack(spacing: PrismediaSpacing.extraLarge) {
                HStack(alignment: .top, spacing: PrismediaSpacing.medium) {
                    RemotePosterImage(
                        path: nil,
                        fallbackSeed: "Compact Video",
                        systemImage: "film"
                    )
                    .aspectRatio(16.0 / 9.0, contentMode: .fit)
                    .frame(width: 52)

                    RemotePosterImage(
                        path: nil,
                        fallbackSeed: "Compact Person",
                        systemImage: "person.crop.rectangle"
                    )
                    .aspectRatio(4.0 / 5.0, contentMode: .fit)
                    .frame(width: 52)

                    RemotePosterImage(
                        path: nil,
                        fallbackSeed: "Compact Studio",
                        systemImage: "building.2"
                    )
                    .aspectRatio(EntityKind.studio.thumbnailAspectRatio, contentMode: .fit)
                    .frame(width: 52)
                }

                RemotePosterImage(path: nil)
                    .aspectRatio(16.0 / 9.0, contentMode: .fit)
                    .prismediaCard()

                RemotePosterImage(
                    path: "/preview/missing.jpg",
                    fallbackSeed: "Midnight Console Vol. 1",
                    systemImage: "book"
                )
                .aspectRatio(2.0 / 3.0, contentMode: .fit)
                .prismediaCard()
            }
            .padding(PrismediaSpacing.extraLarge)
            .background(PrismediaBackdrop())
        }
    }
#endif
