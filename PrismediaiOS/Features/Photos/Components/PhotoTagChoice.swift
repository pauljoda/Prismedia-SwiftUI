import SwiftUI

/// The tags whose photos a page shows, and tags those photos often have besides.
struct PhotoTagChoice: View {
    let chosen: [PhotoTag]
    let related: [PhotoTag]
    let toggle: (PhotoTag) -> Void

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: PrismediaSpacing.small) {
                ForEach(chosen) { tag in PhotoTagChip(name: tag.name, isChosen: true) { toggle(tag) } }
                if !related.isEmpty {
                    Image(systemName: "plus")
                        .font(.footnote)
                        .foregroundStyle(PrismediaColor.textMuted)
                        .accessibilityHidden(true)
                    ForEach(related) { tag in PhotoTagChip(name: tag.name, count: tag.count) { toggle(tag) } }
                }
            }
        }
        .contentMargins(.horizontal, PrismediaSpacing.large, for: .scrollContent)
        .scrollIndicators(.hidden)
        .padding(.bottom, PrismediaSpacing.small)
    }
}

#if DEBUG && os(iOS)
    #Preview("Photo Tag Choice") {
        PhotosPreview { _ in
            PhotoTagChoice(
                chosen: Array(PhotosPreviewLibrary.tags.prefix(1)),
                related: Array(PhotosPreviewLibrary.tags.dropFirst())
            ) { _ in }
        }
    }
#endif
