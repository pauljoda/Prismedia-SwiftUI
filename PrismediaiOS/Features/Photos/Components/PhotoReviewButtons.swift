#if os(iOS)
    import SwiftUI

    /// The three ways to go on from a photo.
    struct PhotoReviewButtons: View {
        let subject: PhotoReviewSubject
        let perform: (PhotoReviewAction) -> Void

        var body: some View {
            HStack(spacing: PrismediaSpacing.small) {
                button("Trash", systemImage: "trash") { perform(.trash) }
                    .buttonStyle(.glass)
                    .foregroundStyle(PrismediaColor.destructive)
                button("Skip", systemImage: "arrow.right") { perform(.skip) }
                    .buttonStyle(.glass)
                button(keepTitle, systemImage: "checkmark") { perform(.keep) }
                    .buttonStyle(.glassProminent)
                    .foregroundStyle(subject.canKeep ? PrismediaColor.onAccent : PrismediaColor.textSecondary)
                    .disabled(!subject.canKeep)
                    .accessibilityIdentifier("photos.review.keep")
            }
            .buttonBorderShape(.roundedRectangle(radius: PrismediaRadius.control))
        }

        private var keepTitle: LocalizedStringKey {
            subject.setsDate ? "Save Date" : subject.setsPlace ? "Save Place" : "Keep"
        }

        private func button(
            _ title: LocalizedStringKey, systemImage: String, action: @escaping () -> Void
        ) -> some View {
            Button(action: action) {
                VStack(spacing: PrismediaSpacing.extraSmall) {
                    Image(systemName: systemImage).font(.title3.weight(.semibold)).frame(height: 24)
                    Text(title).font(.footnote.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8)
                }
                .frame(maxWidth: .infinity, minHeight: 52)
            }
        }
    }

    #if DEBUG
        #Preview("Photo Review Buttons") {
            PhotosPreview { _ in PhotoReviewButtons(subject: PhotosPreviewLibrary.subject()) { _ in } }
        }
    #endif
#endif
