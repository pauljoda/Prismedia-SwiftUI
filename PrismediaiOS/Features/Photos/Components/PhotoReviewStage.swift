#if os(iOS)
    import SwiftUI

    /// The photo to decide on. Swiping it to the right keeps it, and to the left moves it to the trash.
    struct PhotoReviewStage: View {
        @Environment(PrismediaAppEnvironment.self) private var environment
        @Environment(\.displayScale) private var displayScale
        @Environment(\.accessibilityReduceMotion) private var reduceMotion
        @State private var image: CGImage?
        @State private var offset: CGFloat = 0
        @State private var width: CGFloat = 0
        @State private var isSharp = false
        let photo: EntityThumbnail
        let sourceLoader: (any EntityImageSourceLoading)?
        let canKeep: Bool
        let keep: () -> Void
        let trash: () -> Void
        let open: () -> Void

        /// How far a photo has to be moved to decide on it.
        private static let threshold: CGFloat = 110
        /// Longest side of the largest version the server makes besides the original.
        private static let previewPixels = 960

        var body: some View {
            Color.clear
                .overlay {
                    if let image {
                        Image(decorative: image, scale: 1)
                            .resizable()
                            .scaledToFit()
                            .clipShape(.rect(cornerRadius: PrismediaRadius.control))
                            .overlay(alignment: .bottomLeading) { duration }
                            .overlay { verdict }
                            .offset(x: offset)
                            .rotationEffect(.degrees(reduceMotion ? 0 : offset / 40))
                            // A button would also open the photo at the end of a swipe.
                            .gesture(drag.exclusively(before: TapGesture().onEnded(open)))
                            .accessibilityElement()
                            .accessibilityLabel(photo.title)
                            .accessibilityAddTraits([.isImage, .isButton])
                            .accessibilityAction { open() }
                    } else {
                        ProgressView()
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(.horizontal, PrismediaSpacing.large)
                .onGeometryChange(for: CGFloat.self, of: \.size.width) { width = $0 }
                .sensoryFeedback(.impact(weight: .light), trigger: abs(offset) > Self.threshold)
                .task { await load() }
                .task(id: width * displayScale > CGFloat(Self.previewPixels) * 1.2) { await sharpen() }
                .accessibilityIdentifier("photos.review.photo")
        }

        @ViewBuilder
        private var duration: some View {
            if let duration = PhotoDateText.duration(photo.durationSeconds) {
                Label(duration, systemImage: "play.fill")
                    .font(.footnote.weight(.semibold).monospacedDigit())
                    .padding(PrismediaSpacing.small)
                    .background(PrismediaColor.mediaOverlayGlassTint, in: .rect(cornerRadius: PrismediaRadius.compact))
                    .padding(PrismediaSpacing.small)
            }
        }

        /// What letting go would do.
        @ViewBuilder
        private var verdict: some View {
            if offset != 0, offset < 0 || canKeep {
                Image(systemName: offset > 0 ? "checkmark" : "trash")
                    .font(.largeTitle.weight(.semibold))
                    .frame(width: 84, height: 84)
                    .background(.black.opacity(0.6), in: .circle)
                    .foregroundStyle(offset > 0 ? PrismediaColor.onMedia : PrismediaColor.destructive)
                    .opacity(min(1, abs(offset) / Self.threshold))
                    .accessibilityHidden(true)
            }
        }

        private var drag: some Gesture {
            DragGesture(minimumDistance: 12)
                .onChanged { value in
                    // A photo that cannot be kept yet gives way a little and no more.
                    offset =
                        value.translation.width > 0 && !canKeep ? value.translation.width / 5 : value.translation.width
                }
                .onEnded { value in
                    let distance = abs(offset) > Self.threshold ? offset : value.predictedEndTranslation.width / 2
                    guard abs(distance) > Self.threshold, distance < 0 || canKeep else {
                        withAnimation(.snappy) { offset = 0 }
                        return
                    }
                    withAnimation(.easeOut(duration: 0.18)) {
                        offset = distance > 0 ? width * 1.2 : -width * 1.2
                    } completion: {
                        distance > 0 ? keep() : trash()
                    }
                }
        }

        private func load() async {
            let paths = [photo.coverThumbURL, photo.coverThumb2xURL ?? photo.coverURL]
            for url in paths.compactMap({ environment.client?.assetURL(for: $0) }) {
                if let loaded = try? await environment.photoArtworkLoader.image(
                    for: url, maxPixelSize: Self.previewPixels),
                    !Task.isCancelled, !isSharp
                {
                    image = loaded
                }
            }
        }

        /// Puts the original in place on a screen where the preview would look soft.
        private func sharpen() async {
            let pixels = width * displayScale
            guard !isSharp, pixels > CGFloat(Self.previewPixels) * 1.2, photo.durationSeconds == nil else { return }
            // Photos that are decided on at a glance never load it.
            try? await Task.sleep(for: .milliseconds(350))
            guard !Task.isCancelled, let sourceLoader,
                let data = try? await sourceLoader.loadEntitySourceData(id: photo.id)
            else { return }
            let decoding = Task.detached(priority: .userInitiated) {
                EntityImageStillDecoder.decode(data: data, maximumPixelSize: Int(pixels))
            }
            guard let original = await decoding.value, !Task.isCancelled else { return }
            isSharp = true
            image = original
        }
    }

    #if DEBUG
        #Preview("Photo Review Stage") {
            PhotosPreview { photos in
                PhotoReviewStage(
                    photo: PhotosPreviewLibrary.photos[3], sourceLoader: photos.detail.imageSourceLoader, canKeep: true,
                    keep: {}, trash: {},
                    open: {})
            }
        }
    #endif
#endif
