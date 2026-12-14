#if os(iOS)
    import SwiftUI

    /// What is known about a photo under review and what can be done with it, next to the photo on a large
    /// screen or below it when that is held upright.
    struct PhotoReviewPanel: View {
        let subject: PhotoReviewSubject
        /// Whether the panel has the full height of the screen.
        let isTall: Bool
        let perform: (PhotoReviewAction) -> Void

        var body: some View {
            VStack(alignment: .leading, spacing: PrismediaSpacing.medium) {
                if isTall {
                    facts
                    opinion
                    ScrollView { tags.frame(maxHeight: .infinity, alignment: .top) }
                        .scrollBounceBehavior(.basedOnSize)
                        .scrollIndicators(.hidden)
                } else {
                    HStack(alignment: .top) {
                        facts
                        Spacer()
                        opinion.fixedSize()
                    }
                    tags
                }
                if subject.setsDate || subject.setsPlace { PhotoReviewField(subject: subject, perform: perform) }
                PhotoReviewButtons(subject: subject, perform: perform)
            }
            .padding(PrismediaSpacing.large)
            .background(PrismediaColor.groupedContentBackground, in: .rect(cornerRadius: PrismediaRadius.panel))
        }

        private var facts: some View {
            VStack(alignment: .leading, spacing: PrismediaSpacing.small) {
                Text(subject.takenAt.map { PhotoDateText.date($0.day) } ?? subject.photo.title)
                    .font(.title3.weight(.semibold))
                    .lineLimit(1)
                    .truncationMode(.middle)
                VStack(alignment: .leading, spacing: PrismediaSpacing.extraSmall) {
                    fact(subject.takenAt?.formatted(date: .omitted, time: .shortened), systemImage: "clock")
                    fact(subject.facts?.photo.placeName, systemImage: "mappin.and.ellipse")
                    fact(subject.facts?.camera, systemImage: "camera")
                    fact(subject.facts?.exposure, systemImage: "camera.aperture")
                    fact(subject.photo.subtitle, systemImage: "folder")
                }
            }
            .accessibilityElement(children: .combine)
        }

        private var opinion: some View {
            HStack(spacing: 0) {
                EntityDetailStarRatingControl(value: subject.photo.rating, isDisabled: false) { perform(.rate($0)) }
                    // The stars line up with the text around them, not with the space for a finger.
                    .padding(.leading, isTall ? -PrismediaSpacing.small : 0)
                if isTall { Spacer(minLength: 0) }
                PhotoFavoriteButton(isFavorite: subject.photo.isFavorite) { perform(.favorite) }
            }
        }

        private var tags: some View {
            EntityTagsFlowLayout(horizontalSpacing: PrismediaSpacing.small, verticalSpacing: 0) {
                PhotoReviewTagChips(subject: subject, showsTitles: true, perform: perform)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }

        @ViewBuilder
        private func fact(_ value: String?, systemImage: String) -> some View {
            if let value, !value.isEmpty {
                HStack(spacing: PrismediaSpacing.small) {
                    Image(systemName: systemImage)
                        .foregroundStyle(PrismediaColor.textMuted)
                        .frame(width: 20)
                        .accessibilityHidden(true)
                    Text(value).lineLimit(1).truncationMode(.middle)
                }
                .font(.footnote.monospacedDigit())
                .foregroundStyle(PrismediaColor.textSecondary)
            }
        }
    }

    #if DEBUG
        #Preview("Photo Review Panel") {
            PhotosPreview { _ in
                PhotoReviewPanel(subject: PhotosPreviewLibrary.subject(), isTall: true) { _ in }
                    .frame(maxWidth: 312)
            }
        }

        #Preview("Photo Review Panel, Below", traits: .fixedLayout(width: 669, height: 340)) {
            PhotosPreview { _ in
                PhotoReviewPanel(subject: PhotosPreviewLibrary.subject(), isTall: false) { _ in }
                    .frame(maxWidth: .infinity)
            }
        }
    #endif
#endif
