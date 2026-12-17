#if os(tvOS)
    import SwiftUI

    struct TVPhotoDayShelf: View {
        let day: PhotoDay
        let store: PhotoTimelineStore
        let open: (Int) -> Void

        var body: some View {
            VStack(alignment: .leading, spacing: PrismediaSpacing.medium) {
                HStack(alignment: .firstTextBaseline, spacing: PrismediaSpacing.large) {
                    Text(PhotoDateText.day(day.date)).font(.title2.bold())
                    Text(day.shapes.count, format: .number)
                        .font(.callout.monospacedDigit())
                        .foregroundStyle(PrismediaColor.textSecondary)
                }
                .padding(.horizontal, PrismediaLayout.televisionContentInset)

                ScrollView(.horizontal) {
                    LazyHStack(spacing: PrismediaSpacing.extraLarge) {
                        ForEach(day.positions, id: \.self) { position in
                            tile(position)
                                .task(id: store.need(position)) { await store.loadPhotos(at: position..<(position + 1)) }
                        }
                    }
                    .padding(.horizontal, PrismediaLayout.televisionContentInset)
                    .padding(.vertical, PrismediaSpacing.medium)
                }
                .scrollIndicators(.hidden)
                .scrollClipDisabled()
            }
            .focusSection()
        }

        private func tile(_ position: Int) -> some View {
            let photo = store.photo(at: position)
            let height = PrismediaLayout.televisionPhotoHeight
            let ratio = CGFloat(day.shapes[position - day.start]) / 100
            let size = CGSize(width: height * (ratio > 0 ? ratio : 1), height: height)
            return Button { open(position) } label: {
                PhotoThumbnailImage(photo: photo, size: size)
                    .clipShape(.rect(cornerRadius: PrismediaRadius.control))
            }
            .buttonStyle(.card)
            .disabled(photo == nil)
            .accessibilityLabel(photo?.title ?? "Loading Photo")
            .accessibilityIdentifier("tv.photos.item.\(position)")
        }
    }
#endif
