import SwiftUI

/// Shows whether something is picked.
struct PhotoCheckmark: View {
    let isSelected: Bool

    var body: some View {
        Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
            .font(.title3)
            .symbolRenderingMode(.palette)
            .foregroundStyle(
                isSelected ? PrismediaColor.onAccent : PrismediaColor.onMedia,
                isSelected ? PrismediaColor.onMedia : PrismediaColor.onMedia
            )
            .shadow(color: .black.opacity(0.5), radius: 2)
            .accessibilityHidden(true)
    }
}

#if DEBUG && os(iOS)
    #Preview("Photo Checkmarks") {
        PhotosPreview { _ in
            HStack {
                PhotoCheckmark(isSelected: false)
                PhotoCheckmark(isSelected: true)
            }
        }
    }
#endif
