#if os(iOS)
    import SwiftUI

    /// What can be done with a photo under review, below the photo on a narrow screen.
    struct PhotoReviewControls: View {
        let subject: PhotoReviewSubject
        let perform: (PhotoReviewAction) -> Void

        var body: some View {
            VStack(spacing: PrismediaSpacing.medium) {
                HStack(spacing: 0) {
                    Text(caption)
                        .font(.footnote.monospacedDigit())
                        .foregroundStyle(PrismediaColor.textSecondary)
                        .lineLimit(2)
                    Spacer(minLength: PrismediaSpacing.medium)
                    PhotoRatingMenu(rating: subject.photo.rating) { perform(.rate($0)) }
                        .labelStyle(.iconOnly)
                        .font(.title3)
                        .buttonStyle(.borderless)
                        .frame(minWidth: 44, minHeight: 44)
                    PhotoFavoriteButton(isFavorite: subject.photo.isFavorite) { perform(.favorite) }
                }
                .padding(.horizontal, PrismediaSpacing.large)
                ScrollView(.horizontal) {
                    HStack(spacing: PrismediaSpacing.small) { PhotoReviewTagChips(subject: subject, perform: perform) }
                }
                .contentMargins(.horizontal, PrismediaSpacing.large, for: .scrollContent)
                .scrollIndicators(.hidden)
                Group {
                    if subject.setsDate || subject.setsPlace { PhotoReviewField(subject: subject, perform: perform) }
                    PhotoReviewButtons(subject: subject, perform: perform)
                }
                .padding(.horizontal, PrismediaSpacing.large)
            }
        }

        /// When and where the photo was taken, as far as that is known.
        private var caption: String {
            let known = [subject.takenAt?.formatted(), subject.facts?.photo.placeName].compactMap(\.self)
            return known.isEmpty ? subject.photo.title : known.joined(separator: " · ")
        }
    }

    #if DEBUG
        #Preview("Photo Review Controls") {
            PhotosPreview { _ in PhotoReviewControls(subject: PhotosPreviewLibrary.subject()) { _ in } }
        }
    #endif
#endif
