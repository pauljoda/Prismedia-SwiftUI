import SwiftUI

/// A photo filling the box its host sized for it.
struct PhotoThumbnailImage: View {
    @Environment(PrismediaAppEnvironment.self) private var environment
    @Environment(\.displayScale) private var displayScale
    @State private var loaded: Loaded?
    let photo: EntityThumbnail?
    let size: CGSize

    private struct Request: Hashable {
        let url: URL?
        /// Longest side to decode, which follows the size of the box.
        let pixels: Int
    }

    private struct Loaded {
        let request: Request
        let image: CGImage
    }

    var body: some View {
        PrismediaColor.groupedContentBackground
            .overlay {
                if let image {
                    Image(decorative: image, scale: 1)
                        .resizable()
                        .scaledToFill()
                }
            }
            .frame(width: size.width, height: size.height)
            .clipped()
            .contentShape(.rect)
            .task(id: request) { await load() }
    }

    private var pixels: CGFloat { max(size.width, size.height) * displayScale }

    private var url: URL? {
        // The small version is 480 pixels wide. Stretching it a little is hard to see and loads much faster.
        let path = pixels > 720 ? photo?.coverThumb2xURL ?? photo?.coverThumbURL : photo?.coverThumbURL
        return environment.client?.assetURL(for: path ?? photo?.coverURL)
    }

    private var decodedSize: Int {
        switch pixels {
        case ...240: 240
        case ...480: 480
        default: 960
        }
    }

    private var request: Request { Request(url: url, pixels: decodedSize) }

    private var image: CGImage? {
        if let loaded, loaded.request.url == url { return loaded.image }
        return cached
    }

    private var cached: CGImage? {
        url.flatMap { environment.photoArtworkLoader.cachedImage(for: $0, maxPixelSize: decodedSize) }
    }

    private func load() async {
        let request = request
        guard let url = request.url, loaded?.request != request else { return }
        if let cached {
            // Held here as well, because the cache may let go of it while it is on screen.
            loaded = Loaded(request: request, image: cached)
            return
        }
        // Photos that only pass by while scrolling fast are never requested.
        try? await Task.sleep(for: .milliseconds(60))
        guard !Task.isCancelled,
            let image = try? await environment.photoArtworkLoader.image(for: url, maxPixelSize: request.pixels),
            !Task.isCancelled
        else { return }
        loaded = Loaded(request: request, image: image)
    }
}

#if DEBUG && os(iOS)
    #Preview("Photo Thumbnail") {
        PhotosPreview { _ in
            PhotoThumbnailImage(photo: PhotosPreviewLibrary.photos[0], size: CGSize(width: 240, height: 160))
        }
    }
#endif
