import SwiftUI

/// A photo filling the box its host sized for it.
struct PhotoThumbnailImage: View {
    @Environment(PrismediaAppEnvironment.self) private var environment
    @Environment(\.displayScale) private var displayScale
    @State private var loaded: Loaded?
    let photo: EntityThumbnail?
    let size: CGSize

    private struct Loaded {
        let url: URL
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
            .task(id: url) { await load() }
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

    private var image: CGImage? {
        guard let url else { return nil }
        if let loaded, loaded.url == url { return loaded.image }
        return environment.photoArtworkLoader.cachedImage(for: url, maxPixelSize: decodedSize)
    }

    private func load() async {
        guard let url, image == nil else { return }
        // Photos that only pass by while scrolling fast are never requested.
        try? await Task.sleep(for: .milliseconds(60))
        guard !Task.isCancelled,
            let image = try? await environment.photoArtworkLoader.image(for: url, maxPixelSize: decodedSize),
            !Task.isCancelled
        else { return }
        loaded = Loaded(url: url, image: image)
    }
}
