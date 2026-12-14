import SwiftUI

/// The name of a list to review with how much of it is left.
struct PhotoReviewTitle: View {
    let list: PhotoReviewList
    let left: Int

    var body: some View {
        VStack(spacing: PrismediaSpacing.extraSmall) {
            Text(list.title).font(.subheadline.weight(.semibold))
            if left > 0 {
                Text("\(left) left")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(PrismediaColor.textSecondary)
                    .contentTransition(.numericText())
            }
        }
        // A toolbar that is replaced while a device unfolds can offer it no width at all.
        .fixedSize()
        .accessibilityElement(children: .combine)
    }
}

#if DEBUG && os(iOS)
    #Preview("Photo Review Title") {
        PhotosPreview { _ in
            NavigationStack {
                Color.clear.toolbar {
                    ToolbarItem(placement: .principal) { PhotoReviewTitle(list: .untagged, left: 702) }
                }
            }
        }
    }
#endif
