import SwiftUI

/// What a photo on the whole screen is called, readable over any picture.
struct PhotoViewerTitle: View {
    let title: String
    var caption: String?

    var body: some View {
        VStack(spacing: 0) {
            Text(title).font(.subheadline.weight(.semibold).monospacedDigit())
            if let caption { Text(caption).font(.caption).foregroundStyle(PrismediaColor.onMedia.opacity(0.8)) }
        }
        .lineLimit(1)
        .padding(.horizontal, PrismediaSpacing.medium)
        .frame(minHeight: 44)
        .glassEffect(.regular, in: .rect(cornerRadius: PrismediaRadius.panel))
        .accessibilityElement(children: .combine)
    }
}

#if DEBUG && os(iOS)
    #Preview("Photo Viewer Title") {
        PhotosPreview { _ in
            VStack {
                PhotoViewerTitle(title: "Sat, Dec 12", caption: "7:38 PM · Kyoto, Japan")
                PhotoViewerTitle(title: "2 of 6")
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(LinearGradient(colors: [.white, .black], startPoint: .top, endPoint: .bottom))
        }
    }
#endif
