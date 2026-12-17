#if os(iOS)
    import SwiftUI

    /// One photo or video in the viewer. The small version stands in until the original is there.
    struct PhotoViewerPage: View {
        @Environment(PrismediaAppEnvironment.self) private var environment
        @State private var preview: CGImage?
        @State private var original: CGImage?
        @State private var animation: AnimatedImageSequence?
        @State private var projection: EntityImageMediaProjection?
        @State private var errorMessage: String?
        let photo: EntityThumbnail
        let contentLoader: EntityMediaContentLoader
        let isActive: Bool
        let showsControls: Bool
        let onTap: () -> Void

        var body: some View {
            ZStack {
                if let projection, projection.mediaKind == .video, let path = projection.playbackPath {
                    EntityImageVideoView(
                        entityID: projection.entityID, path: path, title: projection.title,
                        isPlaybackActive: isActive, showsControls: showsControls && isActive
                    )
                    .onTapGesture(perform: onTap)
                } else if let animation {
                    EntityAnimatedImageView(
                        sequence: animation, title: photo.title, isPlaybackActive: isActive,
                        showsControls: showsControls && isActive
                    )
                    .onTapGesture(perform: onTap)
                } else if let image = original ?? preview {
                    ZoomableImage(image: image, isActive: isActive, onTap: onTap)
                        .modifier(StillPictureModifier(
                            id: photo.id, title: photo.title, image: Image(decorative: image, scale: 1),
                            active: isActive && original != nil, showsControls: showsControls
                        ))
                        .accessibilityElement()
                        .accessibilityLabel(photo.title)
                        .accessibilityAddTraits(.isImage)
                } else if errorMessage == nil {
                    ProgressView().tint(PrismediaColor.onMedia)
                }
                if let errorMessage, original == nil {
                    Text(errorMessage)
                        .font(.footnote)
                        .padding(PrismediaSpacing.medium)
                        .glassEffect(.regular, in: .rect(cornerRadius: PrismediaRadius.control))
                        .padding(PrismediaSpacing.extraLarge)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(.rect)
            .task(id: photo.id) { await loadPreview() }
            .task(id: photo.id) { await loadOriginal() }
        }

        private func loadPreview() async {
            let loader = environment.photoArtworkLoader
            let paths = [photo.coverThumbURL, photo.coverThumb2xURL ?? photo.coverURL]
            for url in paths.compactMap({ environment.client?.assetURL(for: $0) }) {
                guard original == nil, !Task.isCancelled else { return }
                if let image = try? await loader.image(for: url, maxPixelSize: 960) { preview = image }
            }
        }

        private func loadOriginal() async {
            do {
                let detail = try await contentLoader.loadDetail(id: photo.id)
                let projection = EntityImageMediaProjection(detail: detail)
                self.projection = projection
                guard projection.mediaKind != .video, projection.sourcePath != nil else { return }
                let data = try await contentLoader.loadSourceData(id: photo.id)
                let decoding = Task.detached(priority: .userInitiated) { () -> (AnimatedImageSequence?, CGImage?) in
                    if projection.mediaKind == .animatedImage, let sequence = AnimatedImageSequence.decode(data: data) {
                        return (sequence, nil)
                    }
                    return (nil, EntityImageStillDecoder.decode(data: data, maximumPixelSize: 6_144))
                }
                (animation, original) = await decoding.value
            } catch is CancellationError {
            } catch {
                if !Task.isCancelled { errorMessage = error.localizedDescription }
            }
        }
    }
#endif
