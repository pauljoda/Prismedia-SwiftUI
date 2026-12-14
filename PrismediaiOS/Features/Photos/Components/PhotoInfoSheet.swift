#if os(iOS)
    import SwiftUI

    /// What is known about a photo.
    struct PhotoInfoSheet: View {
        @Environment(\.dismiss) private var dismiss
        let photo: EntityThumbnail
        let detail: EntityDetail?
        let rate: (Int?) -> Void
        let openDetails: () -> Void

        var body: some View {
            NavigationStack {
                Form {
                    Section {
                        EntityDetailStarRatingControl(value: photo.rating, isDisabled: false, onChange: rate)
                            .frame(maxWidth: .infinity)
                    }
                    if let facts {
                        Section {
                            row(facts.isFileDate ? "File Date" : "Taken", facts.taken)
                            row("Place", facts.photo.placeName ?? facts.coordinates)
                            row("Camera", facts.camera)
                            row("Lens", facts.photo.lensModel)
                            row("Exposure", facts.exposure)
                            row("Focal Length", facts.focalLength)
                        }
                    }
                    Section {
                        row("Name", photo.title)
                        row("Folder", photo.subtitle)
                        row("Size", size)
                        row("Tags", tags)
                    }
                    Section {
                        Button("All Details", systemImage: "list.bullet.rectangle") {
                            dismiss()
                            openDetails()
                        }
                    }
                }
                .navigationTitle("Info")
                .prismediaInlineNavigationTitle()
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        PrismediaToolbarActionButton("Done", systemImage: "checkmark") { dismiss() }
                    }
                }
            }
            .presentationDetents([.medium, .large])
            .presentationBackground(PrismediaColor.groupedContentBackground)
        }

        private var facts: PhotoFacts? {
            detail?.capability(EntityPhotoMetadataCapability.self).map(PhotoFacts.init)
        }

        private var size: String? {
            guard let technical = detail?.capability(EntityTechnicalCapability.self),
                let width = technical.width, let height = technical.height
            else { return nil }
            return ["\(width) × \(height)", technical.format?.uppercased()].compactMap { $0 }.joined(separator: " · ")
        }

        private var tags: String? {
            photo.genres.isEmpty ? nil : photo.genres.joined(separator: ", ")
        }

        @ViewBuilder
        private func row(_ title: LocalizedStringKey, _ value: String?) -> some View {
            if let value, !value.isEmpty {
                LabeledContent(title) {
                    Text(value).multilineTextAlignment(.trailing).textSelection(.enabled)
                }
            }
        }
    }

    #if DEBUG
        #Preview("Photo Information") {
            PhotosPreview { _ in
                PhotoInfoSheet(
                    photo: PhotosPreviewLibrary.photos[0],
                    detail: try? PhotosPreviewLibrary.detail(of: PhotosPreviewLibrary.photos[0]), rate: { _ in },
                    openDetails: {})
            }
        }
    #endif
#endif
