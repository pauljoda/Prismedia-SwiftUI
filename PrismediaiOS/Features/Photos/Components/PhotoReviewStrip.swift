#if os(iOS)
    import SwiftUI

    /// The photos before and after the one under review, with what was decided about them.
    struct PhotoReviewStrip: View {
        let entries: [PhotoReviewEntry]
        let index: Int
        let open: (Int) -> Void

        private static let size = CGSize(width: 72, height: 54)

        var body: some View {
            ScrollViewReader { scroll in
                ScrollView(.horizontal) {
                    LazyHStack(spacing: PrismediaSpacing.extraSmall) {
                        ForEach(Array(entries.enumerated()), id: \.element.photo.id) { position, entry in
                            tile(entry, at: position)
                        }
                    }
                }
                .contentMargins(.horizontal, PrismediaSpacing.large, for: .scrollContent)
                .scrollIndicators(.hidden)
                .frame(height: Self.size.height)
                .onAppear { show(index, in: scroll) }
                .onChange(of: index) { _, index in withAnimation(.snappy) { show(index, in: scroll) } }
            }
        }

        private func show(_ index: Int, in scroll: ScrollViewProxy) {
            guard entries.indices.contains(index) else { return }
            scroll.scrollTo(entries[index].photo.id, anchor: .center)
        }

        private func tile(_ entry: PhotoReviewEntry, at position: Int) -> some View {
            let isCurrent = position == index
            return Button {
                open(position)
            } label: {
                PhotoThumbnailImage(photo: entry.photo, size: Self.size)
                    .opacity(isCurrent || entry.decision == nil ? 1 : 0.4)
                    .overlay(alignment: .bottomTrailing) { mark(entry.decision) }
                    .clipShape(.rect(cornerRadius: PrismediaRadius.badge))
                    .overlay {
                        if isCurrent {
                            RoundedRectangle(cornerRadius: PrismediaRadius.badge)
                                .strokeBorder(PrismediaColor.accent, lineWidth: PrismediaLayout.selectionBorder)
                        }
                    }
            }
            .buttonStyle(.plain)
            .accessibilityLabel(entry.photo.title)
            .accessibilityValue(value(of: entry.decision))
            .accessibilityAddTraits(isCurrent ? .isSelected : [])
        }

        @ViewBuilder
        private func mark(_ decision: PhotoReviewEntry.Decision?) -> some View {
            switch decision {
            case .kept: symbol("checkmark", PrismediaColor.onMedia)
            case .trashed: symbol("trash", PrismediaColor.destructive)
            case .skipped, nil: EmptyView()
            }
        }

        private func symbol(_ name: String, _ color: Color) -> some View {
            Image(systemName: name)
                .font(.caption2.weight(.bold))
                .foregroundStyle(color)
                .frame(width: 20, height: 20)
                .background(.black.opacity(0.6), in: .circle)
                .padding(PrismediaSpacing.extraSmall)
        }

        private func value(of decision: PhotoReviewEntry.Decision?) -> Text {
            switch decision {
            case .kept: Text("Kept")
            case .trashed: Text("In Trash")
            case .skipped, nil: Text(verbatim: "")
            }
        }
    }

    #if DEBUG
        #Preview("Photo Review Strip") {
            PhotosPreview { _ in
                PhotoReviewStrip(
                    entries: PhotosPreviewLibrary.photos.enumerated().map { index, photo in
                        PhotoReviewEntry(photo: photo, decision: [.kept, .trashed, .skipped, nil][min(index, 3)])
                    }, index: 3
                ) { _ in }
            }
        }
    #endif
#endif
